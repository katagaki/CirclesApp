import CoreGraphics
import Foundation
import ORBiT

/// A 16×16 greyscale average of a map, enough to tell whether two files show the same one.
struct MapFingerprint: Sendable {

    static let side = 16
    static let sampleSide = 256
    /// Resized and recompressed copies score 0.99 or more; near-identical pages of one event 0.98.
    static let minimumSimilarity = 0.985

    private let values: [UInt8]

    init?(_ image: CGImage) {
        let sampleSide = Self.sampleSide
        var pixels = [UInt8](repeating: 255, count: sampleSide * sampleSide)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: sampleSide, height: sampleSide, bitsPerComponent: 8,
                bytesPerRow: sampleSide, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: sampleSide, height: sampleSide))
            return true
        }
        guard isDrawn else { return nil }
        let block = sampleSide / Self.side
        values = (0..<Self.side * Self.side).map { index in
            let (row, column) = index.quotientAndRemainder(dividingBy: Self.side)
            var sum = 0
            for pixelRow in row * block..<(row + 1) * block {
                for pixelColumn in column * block..<(column + 1) * block {
                    sum += Int(pixels[pixelRow * sampleSide + pixelColumn])
                }
            }
            return UInt8(sum / (block * block))
        }
    }

    init?(encoded: String) {
        guard let data = Data(base64URL: encoded), data.count == Self.side * Self.side else { return nil }
        values = Array(data)
    }

    var encoded: String { Data(values).base64URL }

    func similarity(to other: MapFingerprint) -> Double {
        let count = Double(values.count)
        let mean = values.reduce(0.0) { $0 + Double($1) } / count
        let otherMean = other.values.reduce(0.0) { $0 + Double($1) } / count
        var (product, square, otherSquare) = (0.0, 0.0, 0.0)
        for (value, otherValue) in zip(values, other.values) {
            let (lhs, rhs) = (Double(value) - mean, Double(otherValue) - otherMean)
            product += lhs * rhs
            square += lhs * lhs
            otherSquare += rhs * rhs
        }
        let scale = (square * otherSquare).squareRoot()
        return scale > 0.0 ? product / scale : 0.0
    }
}
