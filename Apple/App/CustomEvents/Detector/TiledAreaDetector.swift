import Accelerate
import CoreGraphics
import CoreML
import CoreVideo
import Foundation

final class TiledAreaDetector: @unchecked Sendable {

    struct Hit: Sendable {
        var rect: CGRect
        var score: Float
    }

    static let shared: TiledAreaDetector? = Bundle.main
        .url(forResource: "AreaDetector", withExtension: "mlmodelc")
        .flatMap { try? TiledAreaDetector(modelURL: $0) }

    private let model: MLModel
    private let tile = 1024
    private let scales = [1000, 1600]
    private let overlap = 128
    private let edge: CGFloat = 3
    private let levels: [(grid: Int, anchor: Float)] = [(256, 8), (128, 16), (64, 32), (32, 64), (16, 128)]

    init(modelURL: URL, computeUnits: MLComputeUnits = .all) throws {
        let configuration = MLModelConfiguration()
        #if targetEnvironment(simulator)
        configuration.computeUnits = .cpuOnly
        #else
        configuration.computeUnits = computeUnits
        #endif
        model = try MLModel(contentsOf: modelURL, configuration: configuration)
    }

    func detect(in image: CGImage, minimumScore: Float) -> [Hit] {
        guard image.width > 0, image.height > 0,
              let pixels = makePixelBuffer(),
              let input = try? MLDictionaryFeatureProvider(
                dictionary: ["image": MLFeatureValue(pixelBuffer: pixels)]
              ),
              let source = makeBuffer(from: image) else { return [] }
        defer { free(source.data) }

        var hits: [Hit] = []
        for width in scales {
            let scale = CGFloat(width) / CGFloat(image.width)
            let height = max(1, Int((CGFloat(image.height) * scale).rounded()))
            guard let scaled = resize(source, width: width, height: height) else { continue }
            defer { free(scaled.data) }

            for y in origins(height) {
                for x in origins(width) {
                    autoreleasepool {
                        guard copyTile(from: scaled, x: x, y: y, into: pixels),
                              let output = try? model.prediction(from: input) else { return }
                        for hit in decode(output, minimumScore: minimumScore)
                        where isComplete(hit.rect, x: x, y: y, width: width, height: height) {
                            let rect = hit.rect.offsetBy(dx: CGFloat(x), dy: CGFloat(y))
                                .applying(.init(scaleX: 1 / scale, y: 1 / scale))
                            hits.append(Hit(rect: rect, score: hit.score))
                        }
                    }
                }
            }
        }

        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let clipped = hits.map { Hit(rect: $0.rect.intersection(bounds), score: $0.score) }
        return suppress(clipped.filter { !$0.rect.isEmpty })
    }

    private func isComplete(_ rect: CGRect, x: Int, y: Int, width: Int, height: Int) -> Bool {
        let limit = CGFloat(tile) - edge
        return (x == 0 || rect.minX >= edge) && (y == 0 || rect.minY >= edge)
            && (x + tile >= width || rect.maxX <= limit) && (y + tile >= height || rect.maxY <= limit)
    }

    private func origins(_ length: Int) -> [Int] {
        guard length > tile else { return [0] }
        let steps = Int((Double(length - tile) / Double(tile - overlap)).rounded(.up))
        return (0...steps).map { Int((Double($0 * (length - tile)) / Double(steps)).rounded()) }
    }

    private func makePixelBuffer() -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, tile, tile, kCVPixelFormatType_32BGRA, [
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ] as CFDictionary, &buffer)
        return buffer
    }

    private func makeBuffer(from image: CGImage) -> vImage_Buffer? {
        guard let format = vImage_CGImageFormat(
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue)
        ), let buffer = try? vImage_Buffer(cgImage: image, format: format) else { return nil }
        flattenOverWhite(buffer)
        return buffer
    }

    private func flattenOverWhite(_ buffer: vImage_Buffer) {
        for y in 0..<Int(buffer.height) {
            let row = (buffer.data + y * buffer.rowBytes).assumingMemoryBound(to: UInt8.self)
            for x in 0..<Int(buffer.width) where row[x * 4 + 3] != 255 {
                let missing = 255 - row[x * 4 + 3]
                for channel in 0..<4 {
                    row[x * 4 + channel] = UInt8(min(255, Int(row[x * 4 + channel]) + Int(missing)))
                }
            }
        }
    }

    private func resize(_ source: vImage_Buffer, width: Int, height: Int) -> vImage_Buffer? {
        guard var result = try? vImage_Buffer(width: width, height: height, bitsPerPixel: 32) else { return nil }
        var source = source
        guard vImageScale_ARGB8888(&source, &result, nil, vImage_Flags(kvImageNoFlags)) == kvImageNoError else {
            free(result.data)
            return nil
        }
        return result
    }

    private func copyTile(from source: vImage_Buffer, x: Int, y: Int, into buffer: CVPixelBuffer) -> Bool {
        let width = min(tile, Int(source.width) - x)
        let height = min(tile, Int(source.height) - y)
        let start = source.data + y * source.rowBytes + x * 4
        guard !isBlank(start, rowBytes: source.rowBytes, width: width, height: height) else { return false }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return false }
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        memset(base, 0xFF, rowBytes * tile)
        for row in 0..<height {
            memcpy(base + row * rowBytes, start + row * source.rowBytes, width * 4)
        }
        return true
    }

    private func isBlank(_ start: UnsafeMutableRawPointer, rowBytes: Int, width: Int, height: Int) -> Bool {
        var marks = 0
        for y in stride(from: 0, to: height, by: 16) {
            let row = (start + y * rowBytes).assumingMemoryBound(to: UInt8.self)
            for x in stride(from: 0, to: width * 4, by: 64)
            where row[x] < 245 || row[x + 1] < 245 || row[x + 2] < 245 {
                marks += 1
                if marks == 4 { return false }
            }
        }
        return true
    }

    private func decode(_ output: MLFeatureProvider, minimumScore: Float) -> [Hit] {
        guard let scores = output.featureValue(for: "scores")?.multiArrayValue, scores.dataType == .float16,
              let deltas = output.featureValue(for: "deltas")?.multiArrayValue, deltas.dataType == .float16,
              let scoreStep = scores.strides.last?.intValue, deltas.strides.count == 3 else { return [] }
        let rowStep = deltas.strides[1].intValue
        let sideStep = deltas.strides[2].intValue
        let bounds = CGRect(x: 0, y: 0, width: tile, height: tile)
        let threshold = Float16(minimumScore)
        var hits: [Hit] = []

        scores.withUnsafeBytes { rawScores in
            deltas.withUnsafeBytes { rawDeltas in
                let scores = rawScores.assumingMemoryBound(to: Float16.self)
                let deltas = rawDeltas.assumingMemoryBound(to: Float16.self)
                var offset = 0
                for level in levels {
                    let step = tile / level.grid
                    for index in 0..<level.grid * level.grid {
                        let score = scores[(offset + index) * scoreStep]
                        guard score >= threshold else { continue }
                        let sides = (0..<4).map {
                            CGFloat(Float(deltas[(offset + index) * rowStep + $0 * sideStep]) * level.anchor)
                        }
                        let x = CGFloat(index % level.grid * step), y = CGFloat(index / level.grid * step)
                        let rect = CGRect(
                            x: x - sides[0], y: y - sides[1], width: sides[0] + sides[2], height: sides[1] + sides[3]
                        ).intersection(bounds)
                        if !rect.isEmpty { hits.append(Hit(rect: rect, score: Float(score))) }
                    }
                    offset += level.grid * level.grid
                }
            }
        }
        return suppress(hits)
    }

    private func suppress(_ hits: [Hit]) -> [Hit] {
        var kept: [Hit] = []
        for hit in hits.sorted(by: { $0.score > $1.score })
        where !kept.contains(where: { $0.rect.overlap(with: hit.rect) > 0.45 }) {
            kept.append(hit)
        }
        return kept
    }
}

private extension CGRect {
    func overlap(with other: CGRect) -> CGFloat {
        let sharedWidth = min(maxX, other.maxX) - max(minX, other.minX)
        let sharedHeight = min(maxY, other.maxY) - max(minY, other.minY)
        guard sharedWidth > 0, sharedHeight > 0 else { return 0 }
        let shared = sharedWidth * sharedHeight
        return shared / (width * height + other.width * other.height - shared)
    }
}
