import CoreGraphics
import Foundation

public final class MLGlyphRecognizer: @unchecked Sendable {
    public static let defaultModelsDirectory: URL = {
        let sourceFile = URL(fileURLWithPath: #filePath)
        let repoRoot = sourceFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let appResources = repoRoot.appendingPathComponent("Apple/App/Resources", isDirectory: true)
        if FileManager.default.fileExists(atPath: appResources.path) {
            return appResources
        }
        return URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("models", isDirectory: true)
    }()

    public let numberModel: CompactCNN
    public let blockModel: CompactCNN

    public init(numberModel: CompactCNN, blockModel: CompactCNN) {
        self.numberModel = numberModel
        self.blockModel = blockModel
    }

    public static func loadDefault() -> MLGlyphRecognizer? {
        let numURL = defaultModelsDirectory.appendingPathComponent("number-cnn.bin")
        let blkURL = defaultModelsDirectory.appendingPathComponent("block-cnn.bin")
        guard let numModel = try? CompactCNN.load(from: numURL),
              let blkModel = try? CompactCNN.load(from: blkURL) else {
            return nil
        }
        return MLGlyphRecognizer(numberModel: numModel, blockModel: blkModel)
    }

    public func recognize(
        in image: CGImage,
        cells: [DetectedCell],
        islands: [DetectedIsland],
        modalSize: CGSize
    ) -> [TextObservation] {
        let width = image.width
        let height = image.height
        let gray = extractGrayscale(image: image)
        var observations: [TextObservation] = []

        // 1. Classify space numbers inside every detected cell.
        for cell in cells {
            let inset: CGFloat = min(cell.rect.width, cell.rect.height) >= 18 ? 2.0 : 1.0
            let r = cell.rect.insetBy(dx: inset, dy: inset)
            guard let crop = cropGray(gray: gray, imgW: width, imgH: height, rect: r) else { continue }
            let input = SyntheticGlyphDataset.resampleTo24x24Ink(gray: crop.pixels, width: crop.w, height: crop.h)
            // Skip nearly blank cells quickly
            let maxInk = input.max() ?? 0
            if maxInk < 0.18 { continue }

            let logits = numberModel.predict(input: input)
            let (lenClass, lenConf) = softmaxSlice(logits, start: 0, count: 4)
            guard lenClass > 0, lenConf >= 0.45 else { continue }

            let (d0, c0) = softmaxSlice(logits, start: 4, count: 10)
            let (d1, c1) = softmaxSlice(logits, start: 14, count: 10)
            let (d2, c2) = softmaxSlice(logits, start: 24, count: 10)

            let text: String
            let conf: Float
            switch lenClass {
            case 1:
                text = "\(d0)"
                conf = lenConf * c0
            case 2:
                text = "\(d0)\(d1)"
                conf = lenConf * c0 * c1
            default:
                text = "\(d0)\(d1)\(d2)"
                conf = lenConf * c0 * c1 * c2
            }

            if let val = Int(text), val >= 1, val <= 199, conf >= 0.35 {
                observations.append(
                    TextObservation(text: text, rect: cell.rect, source: .mlClassifier, confidence: conf)
                )
            }
        }

        // 2. Find isolated ink components in aisle margins around islands and classify block letters.
        let glyphBoxes = findAisleGlyphBoxes(
            gray: gray, imgW: width, imgH: height,
            cells: cells, islands: islands, modalSize: modalSize
        )
        let vocab = GlyphVocabulary.blockClasses
        for box in glyphBoxes {
            let side = max(box.width, box.height) * 1.25
            let square = CGRect(
                x: box.midX - side * 0.5,
                y: box.midY - side * 0.5,
                width: side,
                height: side
            )
            guard let crop = cropGray(gray: gray, imgW: width, imgH: height, rect: square) else { continue }
            let input = SyntheticGlyphDataset.resampleTo24x24Ink(gray: crop.pixels, width: crop.w, height: crop.h)
            let logits = blockModel.predict(input: input)
            let (bestIdx, conf) = softmaxSlice(logits, start: 0, count: vocab.count)
            if bestIdx > 0 && conf >= 0.45 {
                observations.append(
                    TextObservation(text: vocab[bestIdx], rect: box, source: .mlClassifier, confidence: conf)
                )
            }
        }

        return observations
    }

    private func findAisleGlyphBoxes(
        gray: [UInt8],
        imgW: Int,
        imgH: Int,
        cells: [DetectedCell],
        islands: [DetectedIsland],
        modalSize: CGSize
    ) -> [CGRect] {
        // Mask out cell interiors + borders so we only look at aisle ink.
        var blocked = [UInt8](repeating: 0, count: imgW * imgH)
        for cell in cells {
            let r = cell.rect.insetBy(dx: -1.5, dy: -1.5)
            let x0 = max(0, Int(floor(r.minX)))
            let x1 = min(imgW - 1, Int(ceil(r.maxX)))
            let y0 = max(0, Int(floor(r.minY)))
            let y1 = min(imgH - 1, Int(ceil(r.maxY)))
            if x0 <= x1 && y0 <= y1 {
                for y in y0...y1 {
                    let row = y * imgW
                    for x in x0...x1 { blocked[row + x] = 1 }
                }
            }
        }

        // Only inspect pixels within aisle bands around islands.
        let cellUnit = max(modalSize.width, modalSize.height)
        let margin = max(18.0, cellUnit * 2.2)
        var inSearchBand = [UInt8](repeating: 0, count: imgW * imgH)
        for island in islands {
            let r = island.bounds.insetBy(dx: -margin, dy: -margin)
            let x0 = max(0, Int(floor(r.minX)))
            let x1 = min(imgW - 1, Int(ceil(r.maxX)))
            let y0 = max(0, Int(floor(r.minY)))
            let y1 = min(imgH - 1, Int(ceil(r.maxY)))
            if x0 <= x1 && y0 <= y1 {
                for y in y0...y1 {
                    let row = y * imgW
                    for x in x0...x1 {
                        if blocked[row + x] == 0 { inSearchBand[row + x] = 1 }
                    }
                }
            }
        }

        // Connected components of dark ink in search bands.
        var visited = [UInt8](repeating: 0, count: imgW * imgH)
        var queue = [Int]()
        queue.reserveCapacity(512)
        let maxCompSide = Int((cellUnit * 2.6).rounded())
        var rawBoxes: [CGRect] = []

        for y in 1..<(imgH - 1) {
            let row = y * imgW
            for x in 1..<(imgW - 1) {
                let idx = row + x
                if inSearchBand[idx] == 0 || visited[idx] == 1 || gray[idx] >= 175 { continue }

                visited[idx] = 1
                queue.removeAll(keepingCapacity: true)
                queue.append(idx)
                var head = 0
                var minX = x, maxX = x, minY = y, maxY = y
                var count = 0

                while head < queue.count {
                    let cur = queue[head]
                    head += 1
                    count += 1
                    let cy = cur / imgW
                    let cx = cur % imgW
                    if cx < minX { minX = cx }
                    if cx > maxX { maxX = cx }
                    if cy < minY { minY = cy }
                    if cy > maxY { maxY = cy }

                    for dy in -1...1 {
                        let ny = cy + dy
                        if ny < 0 || ny >= imgH { continue }
                        for dx in -1...1 {
                            let nx = cx + dx
                            if nx < 0 || nx >= imgW { continue }
                            let n = ny * imgW + nx
                            if inSearchBand[n] == 1 && visited[n] == 0 && gray[n] < 175 {
                                visited[n] = 1
                                queue.append(n)
                            }
                        }
                    }
                }

                let w = maxX - minX + 1
                let h = maxY - minY + 1
                if count >= 6 && w <= maxCompSide && h <= maxCompSide {
                    rawBoxes.append(CGRect(x: CGFloat(minX), y: CGFloat(minY), width: CGFloat(w), height: CGFloat(h)))
                }
            }
        }

        // Merge multi-stroke components belonging to the same character (e.g. い, う, シ, ケ).
        let mergeGap = max(2.0, cellUnit * 0.28)
        var merged: [CGRect] = []
        var used = [Bool](repeating: false, count: rawBoxes.count)
        for i in 0..<rawBoxes.count where !used[i] {
            var cur = rawBoxes[i]
            used[i] = true
            var grew = true
            while grew {
                grew = false
                let exp = cur.insetBy(dx: -mergeGap, dy: -mergeGap)
                for j in 0..<rawBoxes.count where !used[j] {
                    if exp.intersects(rawBoxes[j]) {
                        let candidate = cur.union(rawBoxes[j])
                        if candidate.width <= cellUnit * 2.2 && candidate.height <= cellUnit * 2.2 {
                            cur = candidate
                            used[j] = true
                            grew = true
                        }
                    }
                }
            }
            let minGlyph = max(6.0, cellUnit * 0.40)
            let maxGlyph = cellUnit * 2.3
            let aspect = cur.width / max(1.0, cur.height)
            if max(cur.width, cur.height) >= minGlyph &&
               max(cur.width, cur.height) <= maxGlyph &&
               aspect >= 0.3 && aspect <= 2.2 {
                merged.append(cur)
            }
        }
        return merged
    }

    private func extractGrayscale(image: CGImage) -> [UInt8] {
        let w = image.width
        let h = image.height
        var buf = [UInt8](repeating: 255, count: w * h)
        buf.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(
                data: ptr.baseAddress,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }
            ctx.setFillColor(gray: 1.0, alpha: 1.0)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return buf
    }

    private func cropGray(gray: [UInt8], imgW: Int, imgH: Int, rect: CGRect) -> (pixels: [UInt8], w: Int, h: Int)? {
        let x0 = max(0, Int(floor(rect.minX)))
        let y0 = max(0, Int(floor(rect.minY)))
        let x1 = min(imgW, Int(ceil(rect.maxX)))
        let y1 = min(imgH, Int(ceil(rect.maxY)))
        let w = x1 - x0
        let h = y1 - y0
        guard w >= 4, h >= 4 else { return nil }
        var out = [UInt8](repeating: 255, count: w * h)
        for row in 0..<h {
            let srcStart = (y0 + row) * imgW + x0
            let dstStart = row * w
            for col in 0..<w {
                out[dstStart + col] = gray[srcStart + col]
            }
        }
        return (out, w, h)
    }
}
