import CoreGraphics
import Foundation
import Vision

public enum RasterDetector {

    public struct Output: Sendable {
        public let candidateRects: [CGRect]
        public let textObservations: [TextObservation]
        public let diagnostics: [String]
    }

    public static func analyze(image: CGImage, config: DetectionConfig, skipOCR: Bool = false) -> Output {
        let width = image.width
        let height = image.height
        let darkMask = buildDarkLineMask(image: image, threshold: config.darkThreshold)
        let rects = findEnclosedCells(darkMask: darkMask, width: width, height: height, config: config)
        let ocrTexts = (!skipOCR && config.useVisionOCR) ? recognizeText(in: image) : []

        let diagnostics = [
            "Raster image: \(width)x\(height) px",
            "Enclosed cell candidates: \(rects.count)",
            "Vision OCR tokens: \(ocrTexts.count)"
        ]
        return Output(candidateRects: rects, textObservations: ocrTexts, diagnostics: diagnostics)
    }

    public static func recognizeText(in image: CGImage) -> [TextObservation] {
        recognizeText(in: image, offset: .zero, scaleBack: 1.0, languages: ["ja-JP", "en-US"])
    }

    public static func recognizeCroppedRegions(
        in image: CGImage,
        cells: [DetectedCell],
        islands: [DetectedIsland],
        modalSize: CGSize
    ) -> [TextObservation] {
        var results: [TextObservation] = []
        let imgBounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)

        // 1. Sample anchor cells (up to 4 per island) and upscale 3x for crisp digit OCR.
        var sampledCellIDs = Set<Int>()
        for island in islands {
            let ids = island.cellIDs
            guard !ids.isEmpty else { continue }
            let sorted = ids.sorted {
                if island.orientation == .vertical {
                    return cells[$0].center.y == cells[$1].center.y ? cells[$0].center.x < cells[$1].center.x : cells[$0].center.y < cells[$1].center.y
                } else {
                    return cells[$0].center.x == cells[$1].center.x ? cells[$0].center.y < cells[$1].center.y : cells[$0].center.x < cells[$1].center.x
                }
            }
            let picks = Set([0, sorted.count / 3, (sorted.count * 2) / 3, sorted.count - 1])
            for p in picks where p >= 0 && p < sorted.count {
                sampledCellIDs.insert(sorted[p])
            }
        }

        var crops: [(sourceRect: CGRect, image: CGImage)] = []
        crops.reserveCapacity(240)

        for id in sampledCellIDs.prefix(160) {
            let r = cells[id].rect.insetBy(dx: 1, dy: 1).intersection(imgBounds)
            guard r.width >= 6, r.height >= 6,
                  let cropped = image.cropping(to: r.integral) else { continue }
            crops.append((r, cropped))
        }

        // 2. Sample aisle margins at both ends of each island for block letters.
        let margin = max(24.0, max(modalSize.width, modalSize.height) * 1.8)
        for island in islands.prefix(80) {
            let b = island.bounds
            let bands: [CGRect] = if island.orientation == .vertical {
                [
                    CGRect(x: b.minX - margin * 0.4, y: b.minY - margin, width: b.width + margin * 0.8, height: margin),
                    CGRect(x: b.minX - margin * 0.4, y: b.maxY, width: b.width + margin * 0.8, height: margin)
                ]
            } else {
                [
                    CGRect(x: b.minX - margin, y: b.minY - margin * 0.3, width: margin, height: b.height + margin * 0.6),
                    CGRect(x: b.maxX, y: b.minY - margin * 0.3, width: margin, height: b.height + margin * 0.6)
                ]
            }
            for rawBand in bands {
                let band = rawBand.intersection(imgBounds)
                guard band.width >= 10, band.height >= 10,
                      let cropped = image.cropping(to: band.integral) else { continue }
                crops.append((band, cropped))
            }
        }

        // Stitch all crops into one upscaled sprite sheet so Vision runs only once.
        guard !crops.isEmpty else { return [] }
        let cols = 12
        let tileW = 140
        let tileH = 100
        let pad = 10
        let rows = (crops.count + cols - 1) / cols
        let sheetW = cols * tileW
        let sheetH = rows * tileH

        guard let ctx = CGContext(
            data: nil,
            width: sheetW,
            height: sheetH,
            bitsPerComponent: 8,
            bytesPerRow: sheetW * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return [] }
        ctx.interpolationQuality = .high
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: sheetW, height: sheetH))

        struct TileMap {
            let sheetRect: CGRect
            let sourceRect: CGRect
            let scale: CGFloat
        }
        var tileMaps: [TileMap] = []
        tileMaps.reserveCapacity(crops.count)

        for (idx, item) in crops.enumerated() {
            let col = idx % cols
            let row = idx / cols
            let maxW = CGFloat(tileW - pad * 2)
            let maxH = CGFloat(tileH - pad * 2)
            let s = min(3.5, min(maxW / CGFloat(item.image.width), maxH / CGFloat(item.image.height)))
            let drawW = CGFloat(item.image.width) * s
            let drawH = CGFloat(item.image.height) * s
            let x = CGFloat(col * tileW) + CGFloat(pad)
            let yTop = CGFloat(row * tileH) + CGFloat(pad)
            let yCG = CGFloat(sheetH) - yTop - drawH
            ctx.draw(item.image, in: CGRect(x: x, y: yCG, width: drawW, height: drawH))
            tileMaps.append(
                TileMap(
                    sheetRect: CGRect(x: x, y: yTop, width: drawW, height: drawH),
                    sourceRect: item.sourceRect,
                    scale: s
                )
            )
        }

        guard let sheetImage = ctx.makeImage() else { return [] }
        let sheetHits = recognizeText(in: sheetImage, offset: .zero, scaleBack: 1.0, languages: ["ja-JP", "en-US"])
        for hit in sheetHits {
            let mid = CGPoint(x: hit.rect.midX, y: hit.rect.midY)
            if let tile = tileMaps.first(where: { $0.sheetRect.insetBy(dx: -6, dy: -6).contains(mid) }) {
                let mapped = CGRect(
                    x: tile.sourceRect.minX + (hit.rect.minX - tile.sheetRect.minX) / tile.scale,
                    y: tile.sourceRect.minY + (hit.rect.minY - tile.sheetRect.minY) / tile.scale,
                    width: hit.rect.width / tile.scale,
                    height: hit.rect.height / tile.scale
                )
                results.append(TextObservation(text: hit.text, rect: mapped, source: .visionOCR, confidence: hit.confidence))
            }
        }
        return results
    }

    private static func cropAndUpscale(image: CGImage, rect: CGRect, scale: CGFloat) -> CGImage? {
        guard let cropped = image.cropping(to: rect.integral) else { return nil }
        let outW = max(1, Int((CGFloat(cropped.width) * scale).rounded()))
        let outH = max(1, Int((CGFloat(cropped.height) * scale).rounded()))
        let pad = 8
        guard let ctx = CGContext(
            data: nil,
            width: outW + pad * 2,
            height: outH + pad * 2,
            bitsPerComponent: 8,
            bytesPerRow: (outW + pad * 2) * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: outW + pad * 2, height: outH + pad * 2))
        ctx.draw(cropped, in: CGRect(x: pad, y: pad, width: outW, height: outH))
        return ctx.makeImage()
    }

    private static func recognizeText(
        in image: CGImage,
        offset: CGPoint,
        scaleBack: CGFloat,
        languages: [String]
    ) -> [TextObservation] {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        var observations: [TextObservation] = []

        let request = VNRecognizeTextRequest { req, _ in
            guard let results = req.results as? [VNRecognizedTextObservation] else { return }
            for item in results {
                guard let candidate = item.topCandidates(1).first else { continue }
                let box = item.boundingBox
                let rect = CGRect(
                    x: offset.x + box.minX * width * scaleBack,
                    y: offset.y + (1.0 - box.maxY) * height * scaleBack,
                    width: box.width * width * scaleBack,
                    height: box.height * height * scaleBack
                )
                let raw = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                if !raw.isEmpty {
                    observations.append(
                        TextObservation(text: raw, rect: rect, source: .visionOCR, confidence: candidate.confidence)
                    )
                }
            }
        }
        request.recognitionLevel = .accurate
        request.recognitionLanguages = languages
        request.usesLanguageCorrection = false
        request.minimumTextHeight = 0.004

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try? handler.perform([request])
        return observations
    }

    private static func buildDarkLineMask(image: CGImage, threshold: Int) -> [UInt8] {
        let width = image.width
        let height = image.height
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        pixels.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(
                data: ptr.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return }
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }

        var mask = [UInt8](repeating: 0, count: width * height)
        pixels.withUnsafeBufferPointer { rgba in
            for i in 0..<(width * height) {
                let r = Int(rgba[i * 4])
                let g = Int(rgba[i * 4 + 1])
                let b = Int(rgba[i * 4 + 2])
                let gray = (299 * r + 587 * g + 114 * b) / 1000
                let sat = max(r, max(g, b)) - min(r, min(g, b))
                if gray < threshold && sat < 75 {
                    mask[i] = 1
                }
            }
        }
        return mask
    }

    private static func findEnclosedCells(
        darkMask: [UInt8],
        width: Int,
        height: Int,
        config: DetectionConfig
    ) -> [CGRect] {
        var visited = [UInt8](repeating: 0, count: width * height)
        var queue = [Int]()
        queue.reserveCapacity(4096)

        let minSide = max(4, Int(config.minCellPixels) - 2)
        let maxSide = Int(config.maxCellPixels) + 2
        var rects: [CGRect] = []

        for y in 1..<(height - 1) {
            let row = y * width
            for x in 1..<(width - 1) {
                let idx = row + x
                if darkMask[idx] == 1 || visited[idx] == 1 { continue }

                visited[idx] = 1
                queue.removeAll(keepingCapacity: true)
                queue.append(idx)

                var head = 0
                var minX = x, maxX = x, minY = y, maxY = y
                var pixelCount = 0
                var touchesBorder = false
                var tooLarge = false

                while head < queue.count {
                    let cur = queue[head]
                    head += 1
                    pixelCount += 1

                    let cy = cur / width
                    let cx = cur % width
                    if cx < minX { minX = cx }
                    if cx > maxX { maxX = cx }
                    if cy < minY { minY = cy }
                    if cy > maxY { maxY = cy }

                    if cx == 0 || cy == 0 || cx == width - 1 || cy == height - 1 {
                        touchesBorder = true
                    }
                    if (maxX - minX + 1) > maxSide * 2 || (maxY - minY + 1) > maxSide * 2 {
                        tooLarge = true
                    }

                    let neighbors = [cur - 1, cur + 1, cur - width, cur + width]
                    for n in neighbors {
                        if n >= 0 && n < width * height && darkMask[n] == 0 && visited[n] == 0 {
                            visited[n] = 1
                            queue.append(n)
                        }
                    }
                }

                if touchesBorder || tooLarge { continue }
                let w = maxX - minX + 1
                let h = maxY - minY + 1
                guard w >= minSide, w <= maxSide, h >= minSide, h <= maxSide else { continue }

                let aspect = CGFloat(w) / CGFloat(h)
                guard aspect >= 0.45 && aspect <= 2.2 else { continue }

                let fillRatio = CGFloat(pixelCount) / CGFloat(w * h)
                guard fillRatio >= 0.55 else { continue }

                rects.append(CGRect(x: CGFloat(minX - 1), y: CGFloat(minY - 1), width: CGFloat(w + 2), height: CGFloat(h + 2)))
            }
        }
        return rects
    }
}
