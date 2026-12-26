import CoreGraphics
import Foundation
import PDFKit

public enum VectorPDFDetector {

    public struct Output: Sendable {
        public let renderedImage: CGImage
        public let candidateRects: [CGRect]
        public let textObservations: [TextObservation]
        public let diagnostics: [String]
    }

    public static func pageCount(url: URL) -> Int {
        PDFDocument(url: url)?.pageCount ?? 1
    }

    public static func analyze(url: URL, config: DetectionConfig) -> Output? {
        guard let document = PDFDocument(url: url),
              config.pageIndex >= 0,
              config.pageIndex < document.pageCount,
              let page = document.page(at: config.pageIndex),
              let cgPage = page.pageRef else {
            return nil
        }

        let mediaBox = page.bounds(for: .mediaBox)
        let scale = config.pdfRenderScale
        let pixelWidth = max(1, Int((mediaBox.width * scale).rounded()))
        let pixelHeight = max(1, Int((mediaBox.height * scale).rounded()))

        guard let rendered = render(page: cgPage, mediaBox: mediaBox, width: pixelWidth, height: pixelHeight) else {
            return nil
        }

        let scanner = PDFPathExtractor(mediaBox: mediaBox, scale: scale)
        let (rawRects, lineSegments) = scanner.extract(from: cgPage)
        let gridRects = extractGridCells(from: lineSegments, config: config)
        let combined = deduplicateRects(rawRects + gridRects)
        let textObservations = extractText(from: page, mediaBox: mediaBox, scale: scale)

        let diagnostics = [
            "PDF page: \(Int(mediaBox.width))x\(Int(mediaBox.height)) pt -> \(pixelWidth)x\(pixelHeight) px",
            "Vector rects: \(rawRects.count), line segments: \(lineSegments.count), grid-derived rects: \(gridRects.count)",
            "PDF text tokens: \(textObservations.count)"
        ]

        let turns = (page.rotation / 90 % 4 + 4) % 4
        let size = CGSize(width: pixelWidth, height: pixelHeight)
        return Output(
            renderedImage: turns == 0 ? rendered : rotated(rendered, clockwiseTurns: turns) ?? rendered,
            candidateRects: combined.map { rotated($0, in: size, clockwiseTurns: turns) },
            textObservations: textObservations.map {
                TextObservation(
                    text: $0.text, rect: rotated($0.rect, in: size, clockwiseTurns: turns),
                    source: $0.source, confidence: $0.confidence
                )
            },
            diagnostics: diagnostics
        )
    }

    public static func largeScale(url: URL, pageIndex: Int) -> CGFloat? {
        guard let box = PDFDocument(url: url)?.page(at: pageIndex)?.bounds(for: .mediaBox),
              box.width > 0, box.height > 0 else { return nil }
        return min(2400 / box.width, 3600 / box.height)
    }

    public static func renderPage(url: URL, pageIndex: Int, scale: CGFloat) -> CGImage? {
        guard let page = PDFDocument(url: url)?.page(at: pageIndex), let cgPage = page.pageRef else { return nil }
        let box = page.bounds(for: .mediaBox)
        return render(
            page: cgPage, mediaBox: box,
            width: max(1, Int((box.width * scale).rounded())), height: max(1, Int((box.height * scale).rounded()))
        )
    }

    public static func readText(url: URL, pageIndex: Int, scale: CGFloat) -> [TextObservation] {
        guard let page = PDFDocument(url: url)?.page(at: pageIndex) else { return [] }
        return extractText(from: page, mediaBox: page.bounds(for: .mediaBox), scale: scale)
    }

    private static func render(page: CGPDFPage, mediaBox: CGRect, width: Int, height: Int) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let sx = CGFloat(width) / mediaBox.width
        let sy = CGFloat(height) / mediaBox.height
        ctx.scaleBy(x: sx, y: sy)
        ctx.translateBy(x: -mediaBox.minX, y: -mediaBox.minY)
        ctx.drawPDFPage(page)
        return ctx.makeImage()
    }

    private static func extractText(from page: PDFPage, mediaBox: CGRect, scale: CGFloat) -> [TextObservation] {
        let count = page.numberOfCharacters
        guard count > 0 else { return [] }
        let pageText = (page.string ?? "") as NSString

        var results: [TextObservation] = []
        var tokenText = ""
        var tokenRect = CGRect.null

        func flushToken() {
            let trimmed = tokenText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !tokenRect.isNull {
                let topLeft = CGRect(
                    x: (tokenRect.minX - mediaBox.minX) * scale,
                    y: (mediaBox.maxY - tokenRect.maxY) * scale,
                    width: tokenRect.width * scale,
                    height: tokenRect.height * scale
                )
                results.append(TextObservation(text: trimmed, rect: topLeft, source: .pdfText, confidence: 1.0))
            }
            tokenText = ""
            tokenRect = .null
        }

        for index in 0..<count {
            // PDFKit returns the previous letter's selection for line breaks.
            if index < pageText.length,
               let scalar = Unicode.Scalar(pageText.character(at: index)),
               CharacterSet.whitespacesAndNewlines.contains(scalar) {
                flushToken()
                continue
            }
            guard let sel = page.selection(for: NSRange(location: index, length: 1)),
                  let ch = sel.string,
                  !ch.isEmpty else {
                flushToken()
                continue
            }
            if ch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                flushToken()
                continue
            }
            let bounds = sel.bounds(for: page)
            if bounds.isEmpty {
                flushToken()
                continue
            }

            if !tokenText.isEmpty, !tokenRect.isNull {
                let sameLine = abs(bounds.midY - tokenRect.midY) < max(bounds.height, tokenRect.height) * 0.45
                let horizontalGap = bounds.minX - tokenRect.maxX
                let maxGap = max(1.5, min(bounds.width, bounds.height) * 0.55)
                if !sameLine || horizontalGap < -bounds.width * 0.4 || horizontalGap > maxGap {
                    flushToken()
                }
            }

            tokenText += ch
            tokenRect = tokenRect.isNull ? bounds : tokenRect.union(bounds)
        }
        flushToken()
        return deduplicateTexts(results)
    }

    private static func deduplicateTexts(_ items: [TextObservation]) -> [TextObservation] {
        var unique: [TextObservation] = []
        unique.reserveCapacity(items.count)
        for item in items {
            let dup = unique.contains { existing in
                existing.text == item.text &&
                abs(existing.rect.minX - item.rect.minX) < 3.0 &&
                abs(existing.rect.minY - item.rect.minY) < 3.0
            }
            if !dup { unique.append(item) }
        }
        return unique
    }

    private struct Segment {
        let a: CGPoint
        let b: CGPoint
    }

    private static func extractGridCells(from segments: [Segment], config: DetectionConfig) -> [CGRect] {
        var horizontals: [(y: CGFloat, x1: CGFloat, x2: CGFloat)] = []
        var verticals: [(x: CGFloat, y1: CGFloat, y2: CGFloat)] = []

        for seg in segments {
            let dx = abs(seg.b.x - seg.a.x)
            let dy = abs(seg.b.y - seg.a.y)
            if dy < 1.5 && dx >= config.minCellPixels * 0.8 {
                horizontals.append(((seg.a.y + seg.b.y) * 0.5, min(seg.a.x, seg.b.x), max(seg.a.x, seg.b.x)))
            } else if dx < 1.5 && dy >= config.minCellPixels * 0.8 {
                verticals.append(((seg.a.x + seg.b.x) * 0.5, min(seg.a.y, seg.b.y), max(seg.a.y, seg.b.y)))
            }
        }
        guard horizontals.count >= 4, verticals.count >= 4 else { return [] }

        let hGroups = clusterPositions(horizontals.map(\.y), tolerance: 2.0)
        let vGroups = clusterPositions(verticals.map(\.x), tolerance: 2.0)

        var rects: [CGRect] = []
        for yi in 0..<(hGroups.count - 1) {
            let y1 = hGroups[yi]
            let y2 = hGroups[yi + 1]
            let h = y2 - y1
            guard h >= config.minCellPixels && h <= config.maxCellPixels else { continue }
            for xi in 0..<(vGroups.count - 1) {
                let x1 = vGroups[xi]
                let x2 = vGroups[xi + 1]
                let w = x2 - x1
                guard w >= config.minCellPixels && w <= config.maxCellPixels else { continue }
                let hasTop = horizontals.contains { abs($0.y - y1) <= 2.5 && $0.x1 <= x1 + 2.5 && $0.x2 >= x2 - 2.5 }
                let hasBottom = horizontals.contains { abs($0.y - y2) <= 2.5 && $0.x1 <= x1 + 2.5 && $0.x2 >= x2 - 2.5 }
                let hasLeft = verticals.contains { abs($0.x - x1) <= 2.5 && $0.y1 <= y1 + 2.5 && $0.y2 >= y2 - 2.5 }
                let hasRight = verticals.contains { abs($0.x - x2) <= 2.5 && $0.y1 <= y1 + 2.5 && $0.y2 >= y2 - 2.5 }
                if hasTop && hasBottom && hasLeft && hasRight {
                    rects.append(CGRect(x: x1, y: y1, width: w, height: h))
                }
            }
        }
        return rects
    }

    private static func clusterPositions(_ values: [CGFloat], tolerance: CGFloat) -> [CGFloat] {
        let sorted = values.sorted()
        var clusters: [CGFloat] = []
        var sum: CGFloat = 0
        var count: CGFloat = 0
        var anchor: CGFloat?

        for v in sorted {
            if let a = anchor, abs(v - a) <= tolerance {
                sum += v
                count += 1
            } else {
                if count > 0 { clusters.append(sum / count) }
                anchor = v
                sum = v
                count = 1
            }
        }
        if count > 0 { clusters.append(sum / count) }
        return clusters
    }

    private static func deduplicateRects(_ rects: [CGRect]) -> [CGRect] {
        struct GridKey: Hashable { let x: Int; let y: Int }
        let bucketSize: CGFloat = 4.0
        var grid: [GridKey: [CGRect]] = [:]
        grid.reserveCapacity(rects.count)
        var unique: [CGRect] = []
        unique.reserveCapacity(rects.count)

        for rect in rects {
            let gx = Int(floor(rect.minX / bucketSize))
            let gy = Int(floor(rect.minY / bucketSize))
            var isDup = false
            outer: for dy in -1...1 {
                for dx in -1...1 {
                    if let bucket = grid[GridKey(x: gx + dx, y: gy + dy)] {
                        for existing in bucket {
                            if abs(existing.minX - rect.minX) < 2.0 &&
                               abs(existing.minY - rect.minY) < 2.0 &&
                               abs(existing.width - rect.width) < 2.0 &&
                               abs(existing.height - rect.height) < 2.0 {
                                isDup = true
                                break outer
                            }
                        }
                    }
                }
            }
            if !isDup {
                unique.append(rect)
                grid[GridKey(x: gx, y: gy), default: []].append(rect)
            }
        }
        return unique
    }

    private final class PDFPathExtractor {
        let mediaBox: CGRect
        let scale: CGFloat
        var ctmStack: [CGAffineTransform] = [.identity]
        var currentSubpath: [CGPoint] = []
        var pendingRects: [CGRect] = []
        var pendingSegments: [Segment] = []
        var collectedRects: [CGRect] = []
        var collectedSegments: [Segment] = []

        init(mediaBox: CGRect, scale: CGFloat) {
            self.mediaBox = mediaBox
            self.scale = scale
        }

        var ctm: CGAffineTransform {
            get { ctmStack.last ?? .identity }
            set {
                if ctmStack.isEmpty { ctmStack.append(newValue) }
                else { ctmStack[ctmStack.count - 1] = newValue }
            }
        }

        func toPixel(_ pt: CGPoint) -> CGPoint {
            let p = pt.applying(ctm)
            return CGPoint(
                x: (p.x - mediaBox.minX) * scale,
                y: (mediaBox.maxY - p.y) * scale
            )
        }

        func flushSubpath(closed: Bool) {
            guard currentSubpath.count >= 2 else {
                currentSubpath.removeAll()
                return
            }
            for i in 0..<(currentSubpath.count - 1) {
                pendingSegments.append(Segment(a: currentSubpath[i], b: currentSubpath[i + 1]))
            }
            if closed, let first = currentSubpath.first, let last = currentSubpath.last {
                if hypot(first.x - last.x, first.y - last.y) > 0.5 {
                    pendingSegments.append(Segment(a: last, b: first))
                }
                if let rect = axisAlignedRect(from: currentSubpath) {
                    pendingRects.append(rect)
                }
            }
            currentSubpath.removeAll()
        }

        func commitPath() {
            flushSubpath(closed: false)
            collectedRects.append(contentsOf: pendingRects)
            collectedSegments.append(contentsOf: pendingSegments)
            pendingRects.removeAll()
            pendingSegments.removeAll()
        }

        func clearPath() {
            currentSubpath.removeAll()
            pendingRects.removeAll()
            pendingSegments.removeAll()
        }

        private func axisAlignedRect(from points: [CGPoint]) -> CGRect? {
            var unique: [CGPoint] = []
            for p in points {
                if !unique.contains(where: { hypot($0.x - p.x, $0.y - p.y) < 1.0 }) {
                    unique.append(p)
                }
            }
            guard unique.count == 4 else { return nil }
            let xs = unique.map(\.x).sorted()
            let ys = unique.map(\.y).sorted()
            guard abs(xs[0] - xs[1]) < 1.5, abs(xs[2] - xs[3]) < 1.5,
                  abs(ys[0] - ys[1]) < 1.5, abs(ys[2] - ys[3]) < 1.5 else {
                return nil
            }
            return CGRect(x: xs[0], y: ys[0], width: xs[3] - xs[0], height: ys[3] - ys[0])
        }

        func extract(from page: CGPDFPage) -> ([CGRect], [Segment]) {
            guard let table = CGPDFOperatorTableCreate() else { return ([], []) }

            let popNum: (CGPDFScannerRef) -> CGFloat? = { scanner in
                var val: CGPDFReal = 0
                return CGPDFScannerPopNumber(scanner, &val) ? CGFloat(val) : nil
            }

            CGPDFOperatorTableSetCallback(table, "q") { _, info in
                guard let info else { return }
                let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                ctx.ctmStack.append(ctx.ctm)
            }
            CGPDFOperatorTableSetCallback(table, "Q") { _, info in
                guard let info else { return }
                let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                if ctx.ctmStack.count > 1 { ctx.ctmStack.removeLast() }
            }
            CGPDFOperatorTableSetCallback(table, "cm") { scanner, info in
                guard let info else { return }
                let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                var f: CGPDFReal = 0, e: CGPDFReal = 0, d: CGPDFReal = 0, c: CGPDFReal = 0, b: CGPDFReal = 0, a: CGPDFReal = 0
                guard CGPDFScannerPopNumber(scanner, &f),
                      CGPDFScannerPopNumber(scanner, &e),
                      CGPDFScannerPopNumber(scanner, &d),
                      CGPDFScannerPopNumber(scanner, &c),
                      CGPDFScannerPopNumber(scanner, &b),
                      CGPDFScannerPopNumber(scanner, &a) else { return }
                let m = CGAffineTransform(a: a, b: b, c: c, d: d, tx: e, ty: f)
                ctx.ctm = m.concatenating(ctx.ctm)
            }
            CGPDFOperatorTableSetCallback(table, "m") { scanner, info in
                guard let info else { return }
                let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                var y: CGPDFReal = 0, x: CGPDFReal = 0
                guard CGPDFScannerPopNumber(scanner, &y), CGPDFScannerPopNumber(scanner, &x) else { return }
                ctx.flushSubpath(closed: false)
                ctx.currentSubpath = [ctx.toPixel(CGPoint(x: x, y: y))]
            }
            CGPDFOperatorTableSetCallback(table, "l") { scanner, info in
                guard let info else { return }
                let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                var y: CGPDFReal = 0, x: CGPDFReal = 0
                guard CGPDFScannerPopNumber(scanner, &y), CGPDFScannerPopNumber(scanner, &x) else { return }
                ctx.currentSubpath.append(ctx.toPixel(CGPoint(x: x, y: y)))
            }
            CGPDFOperatorTableSetCallback(table, "h") { _, info in
                guard let info else { return }
                let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                ctx.flushSubpath(closed: true)
            }
            CGPDFOperatorTableSetCallback(table, "re") { scanner, info in
                guard let info else { return }
                let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                var h: CGPDFReal = 0, w: CGPDFReal = 0, y: CGPDFReal = 0, x: CGPDFReal = 0
                guard CGPDFScannerPopNumber(scanner, &h),
                      CGPDFScannerPopNumber(scanner, &w),
                      CGPDFScannerPopNumber(scanner, &y),
                      CGPDFScannerPopNumber(scanner, &x) else { return }
                let p1 = ctx.toPixel(CGPoint(x: x, y: y))
                let p2 = ctx.toPixel(CGPoint(x: x + w, y: y + h))
                let rect = CGRect(
                    x: min(p1.x, p2.x),
                    y: min(p1.y, p2.y),
                    width: abs(p2.x - p1.x),
                    height: abs(p2.y - p1.y)
                )
                ctx.pendingRects.append(rect)
            }

            for op in ["S", "s", "f", "F", "f*", "B", "B*", "b", "b*"] {
                CGPDFOperatorTableSetCallback(table, op) { _, info in
                    guard let info else { return }
                    let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                    ctx.commitPath()
                }
            }
            CGPDFOperatorTableSetCallback(table, "n") { _, info in
                guard let info else { return }
                let ctx = Unmanaged<PDFPathExtractor>.fromOpaque(info).takeUnretainedValue()
                ctx.clearPath()
            }

            _ = popNum
            let stream = CGPDFContentStreamCreateWithPage(page)
            let scanner = CGPDFScannerCreate(stream, table, Unmanaged.passUnretained(self).toOpaque())
            CGPDFScannerScan(scanner)
            CGPDFScannerRelease(scanner)
            CGPDFContentStreamRelease(stream)
            return (collectedRects, collectedSegments)
        }
    }
}
