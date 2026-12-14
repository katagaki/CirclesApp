import CoreGraphics
import Foundation
import UIKit

public enum SpaceDetectionEngine {

    public static func findBestMapPage(url: URL, config: DetectionConfig) -> Int {
        guard url.pathExtension.lowercased() == "pdf" else { return 0 }
        let count = VectorPDFDetector.pageCount(url: url)
        guard count > 1 else { return 0 }

        var bestPage = 0
        var bestScore = -1
        for page in 0..<min(count, 16) {
            var probe = config
            probe.pageIndex = page
            probe.useVisionOCR = false
            probe.pdfRenderScale = 1.5
            if let (res, _) = detect(url: url, config: probe), res.cells.count > bestScore {
                bestScore = res.cells.count
                bestPage = page
            }
        }
        return bestPage
    }

    public static func detect(url: URL, config: DetectionConfig) -> (DetectionResult, CGImage)? {
        let start = CFAbsoluteTimeGetCurrent()
        let isPDF = url.pathExtension.lowercased() == "pdf"
        let totalPages = isPDF ? VectorPDFDetector.pageCount(url: url) : 1
        var diagnostics: [String] = []
        var image: CGImage?
        var rawRects: [CGRect] = []
        var texts: [TextObservation] = []
        var modeUsed: DetectionMode = config.mode
        var needsCroppedOCR = false

        if isPDF && (config.mode == .auto || config.mode == .vectorPDF) {
            if let pdfOut = VectorPDFDetector.analyze(url: url, config: config) {
                image = pdfOut.renderedImage
                rawRects = pdfOut.candidateRects
                texts = pdfOut.textObservations
                diagnostics.append(contentsOf: pdfOut.diagnostics)
                modeUsed = .vectorPDF

                if config.mode == .auto && rawRects.count < 8 {
                    diagnostics.append("Vector PDF yielded < 8 rects; falling back to raster cell detection")
                    let rasterOut = RasterDetector.analyze(
                        image: pdfOut.renderedImage,
                        config: config,
                        skipOCR: true
                    )
                    rawRects = rasterOut.candidateRects
                    diagnostics.append(contentsOf: rasterOut.diagnostics)
                    modeUsed = .raster
                }
            }
        }

        if image == nil {
            guard let loaded = loadImage(url: url, config: config) else { return nil }
            image = loaded
            let rasterOut = RasterDetector.analyze(image: loaded, config: config, skipOCR: true)
            rawRects = rasterOut.candidateRects
            diagnostics.append(contentsOf: rasterOut.diagnostics)
            modeUsed = .raster
            if config.useVisionOCR { needsCroppedOCR = true }
        }

        guard let finalImage = image else { return nil }

        let (modalSize, filteredRects) = filterByModalCellSize(rects: rawRects, config: config)
        diagnostics.append(
            String(format: "Modal cell: %.1fx%.1f px -> %d cells kept (from %d)", modalSize.width, modalSize.height, filteredRects.count, rawRects.count)
        )

        var cells = filteredRects.enumerated().map { DetectedCell(id: $0.offset, rect: $0.element) }
        var islands = groupIntoIslands(cells: &cells, modalSize: modalSize)
        diagnostics.append("Islands grouped: \(islands.count)")

        if config.useVisionOCR && !cells.isEmpty && !needsCroppedOCR {
            let numericInCell = countNumericTokensInCells(texts: texts, cells: cells)
            if numericInCell < max(3, cells.count / 10) {
                needsCroppedOCR = true
            }
        }

        if needsCroppedOCR && !cells.isEmpty {
            if let ml = MLGlyphRecognizer.loadDefault() {
                let mlStart = CFAbsoluteTimeGetCurrent()
                let mlTokens = ml.recognize(
                    in: finalImage,
                    cells: cells,
                    islands: islands,
                    modalSize: modalSize
                )
                let mlMs = (CFAbsoluteTimeGetCurrent() - mlStart) * 1000.0
                texts.append(contentsOf: mlTokens)
                let numToks = mlTokens.filter { Int($0.text) != nil }.count
                let blkToks = mlTokens.count - numToks
                diagnostics.append(String(format: "ML CNN tokens: %d numbers, %d block labels (%.0f ms)", numToks, blkToks, mlMs))
            } else {
                let ocr = RasterDetector.recognizeCroppedRegions(
                    in: finalImage,
                    cells: cells,
                    islands: islands,
                    modalSize: modalSize
                )
                texts.append(contentsOf: ocr)
                diagnostics.append("Cropped Vision OCR tokens: \(ocr.count)")
            }
        }

        assignOrientations(cells: &cells, islands: islands, modalSize: modalSize, convention: config.abConvention)
        assignBlocksAndNumbers(
            cells: &cells,
            islands: &islands,
            texts: texts,
            modalSize: modalSize,
            chainCollinear: config.chainCollinearIslands
        )

        let verifiedCount = cells.filter { $0.confidence == .verified }.count
        let inferredCount = cells.filter { $0.confidence == .inferred }.count
        diagnostics.append("Numbering: \(verifiedCount) verified, \(inferredCount) inferred, \(cells.count - verifiedCount - inferredCount) unnumbered")

        let elapsed = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
        let result = DetectionResult(
            sourceName: url.lastPathComponent,
            modeUsed: modeUsed,
            pageIndex: config.pageIndex,
            pageCount: totalPages,
            imageWidth: finalImage.width,
            imageHeight: finalImage.height,
            modalCellSize: modalSize,
            cells: cells,
            islands: islands,
            textObservations: texts,
            diagnostics: diagnostics,
            elapsedMs: elapsed
        )
        return (result, finalImage)
    }

    public static func detect(
        cgImage: CGImage,
        sourceName: String,
        config: DetectionConfig
    ) -> (DetectionResult, CGImage) {
        let start = CFAbsoluteTimeGetCurrent()
        var diagnostics: [String] = []
        let rasterOut = RasterDetector.analyze(image: cgImage, config: config, skipOCR: true)
        let rawRects = rasterOut.candidateRects
        diagnostics.append(contentsOf: rasterOut.diagnostics)

        let (modalSize, filteredRects) = filterByModalCellSize(rects: rawRects, config: config)
        var cells = filteredRects.enumerated().map { DetectedCell(id: $0.offset, rect: $0.element) }
        var islands = groupIntoIslands(cells: &cells, modalSize: modalSize)
        var texts: [TextObservation] = []

        if config.useVisionOCR && !cells.isEmpty {
            if let ml = MLGlyphRecognizer.loadDefault() {
                texts.append(contentsOf: ml.recognize(
                    in: cgImage,
                    cells: cells,
                    islands: islands,
                    modalSize: modalSize
                ))
            } else {
                texts.append(contentsOf: RasterDetector.recognizeCroppedRegions(
                    in: cgImage,
                    cells: cells,
                    islands: islands,
                    modalSize: modalSize
                ))
            }
        }

        assignOrientations(cells: &cells, islands: islands, modalSize: modalSize, convention: config.abConvention)
        assignBlocksAndNumbers(
            cells: &cells,
            islands: &islands,
            texts: texts,
            modalSize: modalSize,
            chainCollinear: config.chainCollinearIslands
        )

        let elapsed = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
        let result = DetectionResult(
            sourceName: sourceName,
            modeUsed: .raster,
            pageIndex: 0,
            pageCount: 1,
            imageWidth: cgImage.width,
            imageHeight: cgImage.height,
            modalCellSize: modalSize,
            cells: cells,
            islands: islands,
            textObservations: texts,
            diagnostics: diagnostics,
            elapsedMs: elapsed
        )
        return (result, cgImage)
    }

    private static func loadImage(url: URL, config: DetectionConfig) -> CGImage? {
        if url.pathExtension.lowercased() == "pdf" {
            return VectorPDFDetector.analyze(url: url, config: config)?.renderedImage
        }
        guard let data = try? Data(contentsOf: url),
              let uiImage = UIImage(data: data) else { return nil }
        return normalizedCGImage(from: uiImage)
    }

    public static func normalizedCGImage(from image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cg = image.cgImage {
            return cg
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let normalized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return normalized.cgImage
    }

    private static func countNumericTokensInCells(texts: [TextObservation], cells: [DetectedCell]) -> Int {
        guard !texts.isEmpty, !cells.isEmpty else { return 0 }
        let numericTokens = texts.filter { tok in
            let t = tok.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return !t.isEmpty && t.count <= 3 && Int(t) != nil
        }
        guard !numericTokens.isEmpty else { return 0 }
        var matched = 0
        for tok in numericTokens {
            let center = CGPoint(x: tok.rect.midX, y: tok.rect.midY)
            if cells.contains(where: { $0.rect.insetBy(dx: -3, dy: -3).contains(center) }) {
                matched += 1
            }
        }
        return matched
    }

    private static func filterByModalCellSize(rects: [CGRect], config: DetectionConfig) -> (CGSize, [CGRect]) {
        let valid = rects.filter {
            $0.width >= config.minCellPixels && $0.width <= config.maxCellPixels &&
            $0.height >= config.minCellPixels && $0.height <= config.maxCellPixels
        }
        guard !valid.isEmpty else { return (.zero, []) }

        struct BucketKey: Hashable {
            let shortSide: Int
            let longSide: Int
        }
        var buckets: [BucketKey: [CGRect]] = [:]
        for r in valid {
            let s = Int((min(r.width, r.height) / 2.0).rounded()) * 2
            let l = Int((max(r.width, r.height) / 2.0).rounded()) * 2
            buckets[BucketKey(shortSide: s, longSide: l), default: []].append(r)
        }

        let sortedBuckets = buckets.values.sorted { $0.count > $1.count }
        guard let primary = sortedBuckets.first else { return (.zero, []) }

        let primaryW = primary.map(\.width).reduce(0, +) / CGFloat(primary.count)
        let primaryH = primary.map(\.height).reduce(0, +) / CGFloat(primary.count)
        let tol = config.sizeToleranceRatio

        var targetClusters: [(short: CGFloat, long: CGFloat)] = [(min(primaryW, primaryH), max(primaryW, primaryH))]
        let minSecondaryCount = max(8, Int(Double(primary.count) * 0.08))

        if config.maxSizeClusters > 1 {
            for bucket in sortedBuckets.dropFirst() {
                guard targetClusters.count < config.maxSizeClusters else { break }
                guard bucket.count >= minSecondaryCount else { break }
                let w = bucket.map(\.width).reduce(0, +) / CGFloat(bucket.count)
                let h = bucket.map(\.height).reduce(0, +) / CGFloat(bucket.count)
                let s = min(w, h)
                let l = max(w, h)
                let alreadyCovered = targetClusters.contains {
                    abs(s - $0.short) <= $0.short * tol && abs(l - $0.long) <= $0.long * tol
                }
                if !alreadyCovered {
                    targetClusters.append((s, l))
                }
            }
        }

        let kept = valid.filter { r in
            let s = min(r.width, r.height)
            let l = max(r.width, r.height)
            return targetClusters.contains { target in
                abs(s - target.short) <= target.short * tol &&
                abs(l - target.long) <= target.long * tol
            }
        }
        return (CGSize(width: primaryW, height: primaryH), kept)
    }

    private static func groupIntoIslands(cells: inout [DetectedCell], modalSize: CGSize) -> [DetectedIsland] {
        guard !cells.isEmpty else { return [] }
        let gapTol = max(5.0, min(modalSize.width, modalSize.height) * 0.25)
        let gridStep = max(16.0, max(modalSize.width, modalSize.height) + gapTol * 2.0)

        struct GridKey: Hashable { let x: Int; let y: Int }
        var spatial: [GridKey: [Int]] = [:]
        spatial.reserveCapacity(cells.count)
        for i in 0..<cells.count {
            let gx = Int(floor(cells[i].center.x / gridStep))
            let gy = Int(floor(cells[i].center.y / gridStep))
            spatial[GridKey(x: gx, y: gy), default: []].append(i)
        }

        var visited = [Bool](repeating: false, count: cells.count)
        var islands: [DetectedIsland] = []

        for i in 0..<cells.count where !visited[i] {
            var queue = [i]
            visited[i] = true
            var head = 0
            var memberIDs: [Int] = []
            var bounds = CGRect.null

            while head < queue.count {
                let cur = queue[head]
                head += 1
                memberIDs.append(cur)
                let rect = cells[cur].rect
                bounds = bounds.isNull ? rect : bounds.union(rect)
                let expanded = rect.insetBy(dx: -gapTol, dy: -gapTol)

                let gx = Int(floor(cells[cur].center.x / gridStep))
                let gy = Int(floor(cells[cur].center.y / gridStep))
                for dy in -1...1 {
                    for dx in -1...1 {
                        guard let bucket = spatial[GridKey(x: gx + dx, y: gy + dy)] else { continue }
                        for j in bucket where !visited[j] {
                            if expanded.intersects(cells[j].rect) {
                                visited[j] = true
                                queue.append(j)
                            }
                        }
                    }
                }
            }

            let islandID = islands.count
            for idx in memberIDs {
                cells[idx].islandID = islandID
            }

            let orientation: IslandOrientation
            if memberIDs.count == 1 {
                orientation = .single
            } else if bounds.height >= bounds.width * 1.15 {
                orientation = .vertical
            } else {
                orientation = .horizontal
            }

            islands.append(
                DetectedIsland(
                    id: islandID,
                    cellIDs: memberIDs,
                    bounds: bounds,
                    orientation: orientation
                )
            )
        }
        return islands
    }

    private static func assignOrientations(
        cells: inout [DetectedCell],
        islands: [DetectedIsland],
        modalSize: CGSize,
        convention: ABConvention
    ) {
        let stepX = max(4.0, modalSize.width)
        let stepY = max(4.0, modalSize.height)

        for island in islands {
            let members = island.cellIDs
            for idx in members {
                let c = cells[idx].center
                var hasLeft = false, hasRight = false, hasTop = false, hasBottom = false

                for otherIdx in members where otherIdx != idx {
                    let o = cells[otherIdx].center
                    let dx = o.x - c.x
                    let dy = o.y - c.y
                    if abs(dy) < stepY * 0.55 {
                        if dx < -stepX * 0.4 && dx > -stepX * 1.55 { hasLeft = true }
                        if dx > stepX * 0.4 && dx < stepX * 1.55 { hasRight = true }
                    }
                    if abs(dx) < stepX * 0.55 {
                        if dy < -stepY * 0.4 && dy > -stepY * 1.55 { hasTop = true }
                        if dy > stepY * 0.4 && dy < stepY * 1.55 { hasBottom = true }
                    }
                }

                let comitiaLayout: SpaceLayoutType
                if !hasLeft && hasRight {
                    comitiaLayout = .aOnBottom
                } else if !hasRight && hasLeft {
                    comitiaLayout = .aOnTop
                } else if !hasTop && hasBottom {
                    comitiaLayout = .aOnLeft
                } else if !hasBottom && hasTop {
                    comitiaLayout = .aOnRight
                } else if island.orientation == .horizontal {
                    comitiaLayout = .aOnRight
                } else {
                    comitiaLayout = .aOnBottom
                }

                cells[idx].layout = (convention == .comitia) ? comitiaLayout : flip(comitiaLayout)
            }
        }
    }

    private static func flip(_ layout: SpaceLayoutType) -> SpaceLayoutType {
        switch layout {
        case .aOnLeft: .aOnRight
        case .aOnRight: .aOnLeft
        case .aOnTop: .aOnBottom
        case .aOnBottom: .aOnTop
        case .unknown: .unknown
        }
    }

    private static func assignBlocksAndNumbers(
        cells: inout [DetectedCell],
        islands: inout [DetectedIsland],
        texts: [TextObservation],
        modalSize: CGSize,
        chainCollinear: Bool
    ) {
        let cellDiag = hypot(modalSize.width, modalSize.height)
        var blockLabels: [TextObservation] = []
        var numberAnchors: [(number: Int, obs: TextObservation)] = []

        for obs in texts {
            let trimmed = obs.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if let num = Int(trimmed), num >= 1, num <= 200 {
                numberAnchors.append((num, obs))
            } else if isLikelyBlockLabel(trimmed) {
                blockLabels.append(obs)
            }
        }

        // Match each island to its nearest block label.
        let maxLabelDist = max(80.0, cellDiag * 4.5)
        for i in 0..<islands.count {
            let bounds = islands[i].bounds
            var bestLabel: String?
            var bestDist = maxLabelDist

            for label in blockLabels {
                let p = CGPoint(x: label.rect.midX, y: label.rect.midY)
                let dist = distance(from: p, to: bounds)
                if dist < bestDist {
                    bestDist = dist
                    bestLabel = label.text
                }
            }
            islands[i].blockName = bestLabel
        }

        // Propagate block names across collinear islands separated by pillars/narrow aisles.
        if chainCollinear {
            let maxGap = max(modalSize.width, modalSize.height) * 3.0
            let crossTol = min(modalSize.width, modalSize.height) * 0.65
            var changed = true
            var passes = 0
            while changed && passes < 6 {
                changed = false
                passes += 1
                for i in 0..<islands.count where islands[i].blockName == nil {
                    let a = islands[i]
                    guard a.orientation != .single else { continue }
                    for j in 0..<islands.count where i != j {
                        let b = islands[j]
                        guard let label = b.blockName, b.orientation == a.orientation else { continue }
                        if areCollinearNeighbors(a.bounds, b.bounds, orientation: a.orientation, maxGap: maxGap, crossTol: crossTol) {
                            islands[i].blockName = label
                            changed = true
                            break
                        }
                    }
                }
            }
        }

        for i in 0..<islands.count {
            for cellID in islands[i].cellIDs {
                cells[cellID].blockName = islands[i].blockName
            }
        }

        // Order cells around each island perimeter and interpolate from anchor numbers.
        for i in 0..<islands.count {
            let ordered = orderPerimeter(cellIDs: islands[i].cellIDs, cells: cells, orientation: islands[i].orientation, modalSize: modalSize)
            guard !ordered.isEmpty else { continue }

            var anchors: [(orderIndex: Int, number: Int)] = []
            for (num, obs) in numberAnchors {
                let p = CGPoint(x: obs.rect.midX, y: obs.rect.midY)
                var bestIdx: Int?
                var bestDist = cellDiag * 0.9
                for (ordIdx, cellID) in ordered.enumerated() {
                    let d = hypot(cells[cellID].center.x - p.x, cells[cellID].center.y - p.y)
                    if d < bestDist {
                        bestDist = d
                        bestIdx = ordIdx
                    }
                }
                if let bestIdx, !anchors.contains(where: { $0.orderIndex == bestIdx }) {
                    anchors.append((bestIdx, num))
                }
            }

            islands[i].anchorCount = anchors.count
            let count = ordered.count

            if anchors.count >= 2 {
                let forwardScore = fitDirection(anchors: anchors, count: count, step: 1)
                let reverseScore = fitDirection(anchors: anchors, count: count, step: -1)
                let best = forwardScore.matches >= reverseScore.matches ? forwardScore : reverseScore
                let ratio = Float(best.matches) / Float(anchors.count)
                let isVerified = (anchors.count <= 3 && best.matches == anchors.count) ||
                                 (anchors.count >= 4 && best.matches >= 3 && ratio >= 0.65)

                for (ordIdx, cellID) in ordered.enumerated() {
                    let num = best.baseNumber + best.step * ordIdx
                    if num >= 1 {
                        cells[cellID].spaceNumber = num
                        cells[cellID].confidence = isVerified ? .verified : .inferred
                    }
                }
                islands[i].confidence = isVerified ? .verified : .inferred
            } else if let single = anchors.first {
                let base = single.number - single.orderIndex
                for (ordIdx, cellID) in ordered.enumerated() {
                    let num = max(1, base + ordIdx)
                    cells[cellID].spaceNumber = num
                    cells[cellID].confidence = .inferred
                }
                islands[i].confidence = .inferred
            } else {
                for (ordIdx, cellID) in ordered.enumerated() {
                    cells[cellID].spaceNumber = ordIdx + 1
                    cells[cellID].confidence = islands[i].blockName != nil ? .inferred : .unnumbered
                }
                islands[i].confidence = islands[i].blockName != nil ? .inferred : .unnumbered
            }
        }
    }

    private static func areCollinearNeighbors(
        _ a: CGRect,
        _ b: CGRect,
        orientation: IslandOrientation,
        maxGap: CGFloat,
        crossTol: CGFloat
    ) -> Bool {
        if orientation == .horizontal {
            let alignedY = abs(a.midY - b.midY) <= crossTol && abs(a.height - b.height) <= crossTol
            let gapX = max(a.minX - b.maxX, b.minX - a.maxX, 0)
            return alignedY && gapX <= maxGap
        } else {
            let alignedX = abs(a.midX - b.midX) <= crossTol && abs(a.width - b.width) <= crossTol
            let gapY = max(a.minY - b.maxY, b.minY - a.maxY, 0)
            return alignedX && gapY <= maxGap
        }
    }

    private struct DirectionFit {
        let step: Int
        let baseNumber: Int
        let matches: Int
    }

    private static func fitDirection(
        anchors: [(orderIndex: Int, number: Int)],
        count: Int,
        step: Int
    ) -> DirectionFit {
        var best = DirectionFit(step: step, baseNumber: 1, matches: 0)
        for anchor in anchors {
            let base = anchor.number - step * anchor.orderIndex
            let matches = anchors.filter { base + step * $0.orderIndex == $0.number }.count
            if matches > best.matches {
                best = DirectionFit(step: step, baseNumber: base, matches: matches)
            }
        }
        return best
    }

    private static func orderPerimeter(
        cellIDs: [Int],
        cells: [DetectedCell],
        orientation: IslandOrientation,
        modalSize: CGSize
    ) -> [Int] {
        guard cellIDs.count > 1 else { return cellIDs }

        if orientation == .vertical {
            let xs = cellIDs.map { cells[$0].center.x }
            let midX = ((xs.min() ?? 0) + (xs.max() ?? 0)) * 0.5
            let spanX = (xs.max() ?? 0) - (xs.min() ?? 0)
            if spanX < modalSize.width * 0.5 {
                return cellIDs.sorted { cells[$0].center.y < cells[$1].center.y }
            }
            let leftCol = cellIDs.filter { cells[$0].center.x < midX }.sorted { cells[$0].center.y < cells[$1].center.y }
            let rightCol = cellIDs.filter { cells[$0].center.x >= midX }.sorted { cells[$0].center.y > cells[$1].center.y }
            return leftCol + rightCol
        } else {
            let ys = cellIDs.map { cells[$0].center.y }
            let midY = ((ys.min() ?? 0) + (ys.max() ?? 0)) * 0.5
            let spanY = (ys.max() ?? 0) - (ys.min() ?? 0)
            if spanY < modalSize.height * 0.5 {
                return cellIDs.sorted { cells[$0].center.x < cells[$1].center.x }
            }
            let topRow = cellIDs.filter { cells[$0].center.y < midY }.sorted { cells[$0].center.x < cells[$1].center.x }
            let bottomRow = cellIDs.filter { cells[$0].center.y >= midY }.sorted { cells[$0].center.x > cells[$1].center.x }
            return topRow + bottomRow
        }
    }

    private static func isLikelyBlockLabel(_ text: String) -> Bool {
        guard text.count == 1 else { return false }
        guard let scalar = text.unicodeScalars.first else { return false }
        let v = scalar.value
        let isHiragana = (0x3041...0x3096).contains(v)
        let isKatakana = (0x30A1...0x30FA).contains(v)
        let isLatin = (0x41...0x5A).contains(v) || (0x61...0x7A).contains(v)
        return isHiragana || isKatakana || isLatin
    }

    private static func distance(from p: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - p.x, 0, p.x - rect.maxX)
        let dy = max(rect.minY - p.y, 0, p.y - rect.maxY)
        return hypot(dx, dy)
    }
}
