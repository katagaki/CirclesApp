import Accelerate
import Foundation

public final class CompactCNN: @unchecked Sendable {
    public let outputDim: Int

    // Architecture: 1x24x24 -> Conv(12, 3x3) -> ReLU -> MaxPool2 (12x11x11)
    // -> Conv(24, 3x3) -> ReLU -> MaxPool2 (24x4x4 = 384) -> FC(96) -> ReLU -> FC(outputDim)
    public static let inputSize = 24
    static let c1 = 12
    static let c2 = 24
    static let fc1In = 24 * 4 * 4 // 384
    static let fc1Out = 96

    var w1: [Float] // [12, 9]
    var b1: [Float] // [12]
    var w2: [Float] // [24, 108]
    var b2: [Float] // [24]
    var w3: [Float] // [96, 384]
    var b3: [Float] // [96]
    var w4: [Float] // [outputDim, 96]
    var b4: [Float] // [outputDim]

    private init(outputDim: Int) {
        self.outputDim = outputDim
        self.w1 = [Float](repeating: 0, count: Self.c1 * 9)
        self.b1 = [Float](repeating: 0, count: Self.c1)
        self.w2 = [Float](repeating: 0, count: Self.c2 * Self.c1 * 9)
        self.b2 = [Float](repeating: 0, count: Self.c2)
        self.w3 = [Float](repeating: 0, count: Self.fc1Out * Self.fc1In)
        self.b3 = [Float](repeating: 0, count: Self.fc1Out)
        self.w4 = [Float](repeating: 0, count: outputDim * Self.fc1Out)
        self.b4 = [Float](repeating: 0, count: outputDim)
    }

    // MARK: - Inference

    public func predict(input: [Float]) -> [Float] {
        // im2col for Conv1: input 1x24x24 -> col1 [9, 484] (22*22 = 484)
        let col1 = im2col(input, channels: 1, height: 24, width: 24)
        var conv1 = [Float](repeating: 0, count: Self.c1 * 484)
        cblas_sgemm(
            CblasRowMajor, CblasNoTrans, CblasNoTrans,
            Int32(Self.c1), 484, 9,
            1.0, w1, 9, col1, 484, 0.0, &conv1, 484
        )
        for c in 0..<Self.c1 {
            let bias = b1[c]
            let base = c * 484
            for i in 0..<484 {
                let v = conv1[base + i] + bias
                conv1[base + i] = v > 0 ? v : 0
            }
        }

        // MaxPool 2x2: 12x22x22 -> 12x11x11
        let pool1 = maxPool2x2(conv1, channels: Self.c1, inH: 22, inW: 22)

        // im2col for Conv2: 12x11x11 -> col2 [108, 81] (9*9 = 81)
        let col2 = im2col(pool1, channels: Self.c1, height: 11, width: 11)
        var conv2 = [Float](repeating: 0, count: Self.c2 * 81)
        cblas_sgemm(
            CblasRowMajor, CblasNoTrans, CblasNoTrans,
            Int32(Self.c2), 81, Int32(Self.c1 * 9),
            1.0, w2, Int32(Self.c1 * 9), col2, 81, 0.0, &conv2, 81
        )
        for c in 0..<Self.c2 {
            let bias = b2[c]
            let base = c * 81
            for i in 0..<81 {
                let v = conv2[base + i] + bias
                conv2[base + i] = v > 0 ? v : 0
            }
        }

        // MaxPool 2x2: 24x9x9 -> 24x4x4 = 384 (floor(9/2)=4)
        let pool2 = maxPool2x2(conv2, channels: Self.c2, inH: 9, inW: 9)

        // FC1: 384 -> 96 + ReLU
        var fc1 = [Float](repeating: 0, count: Self.fc1Out)
        cblas_sgemv(
            CblasRowMajor, CblasNoTrans,
            Int32(Self.fc1Out), Int32(Self.fc1In),
            1.0, w3, Int32(Self.fc1In), pool2, 1, 0.0, &fc1, 1
        )
        for i in 0..<Self.fc1Out {
            let v = fc1[i] + b3[i]
            fc1[i] = v > 0 ? v : 0
        }

        // FC2: 96 -> outputDim
        var logits = [Float](repeating: 0, count: outputDim)
        cblas_sgemv(
            CblasRowMajor, CblasNoTrans,
            Int32(outputDim), Int32(Self.fc1Out),
            1.0, w4, Int32(Self.fc1Out), fc1, 1, 0.0, &logits, 1
        )
        for i in 0..<outputDim {
            logits[i] += b4[i]
        }

        return logits
    }

    // MARK: - Helpers

    private func im2col(_ input: [Float], channels: Int, height: Int, width: Int) -> [Float] {
        let outH = height - 2
        let outW = width - 2
        let cols = outH * outW
        var out = [Float](repeating: 0, count: channels * 9 * cols)
        for c in 0..<channels {
            let inBase = c * height * width
            for ky in 0..<3 {
                for kx in 0..<3 {
                    let rowBase = (c * 9 + ky * 3 + kx) * cols
                    for oy in 0..<outH {
                        let srcRow = inBase + (oy + ky) * width + kx
                        let dstRow = rowBase + oy * outW
                        for ox in 0..<outW {
                            out[dstRow + ox] = input[srcRow + ox]
                        }
                    }
                }
            }
        }
        return out
    }

    private func maxPool2x2(_ input: [Float], channels: Int, inH: Int, inW: Int) -> [Float] {
        let outH = inH / 2
        let outW = inW / 2
        var out = [Float](repeating: 0, count: channels * outH * outW)
        for c in 0..<channels {
            let inBase = c * inH * inW
            let outBase = c * outH * outW
            for oy in 0..<outH {
                for ox in 0..<outW {
                    let r0 = inBase + (oy * 2) * inW + (ox * 2)
                    let r1 = r0 + inW
                    out[outBase + oy * outW + ox] = max(input[r0], input[r0 + 1], input[r1], input[r1 + 1])
                }
            }
        }
        return out
    }

    // MARK: - Persistence

    public static func load(from url: URL) throws -> CompactCNN {
        let data = try Data(contentsOf: url)
        var offset = 0
        func readInt32() -> Int32 {
            let v = data.subdata(in: offset..<(offset + 4)).withUnsafeBytes { $0.load(as: Int32.self) }
            offset += 4
            return v
        }
        func readFloats(_ count: Int) -> [Float] {
            let byteCount = count * 4
            let arr = data.subdata(in: offset..<(offset + byteCount)).withUnsafeBytes {
                Array($0.bindMemory(to: Float.self))
            }
            offset += byteCount
            return arr
        }

        let outDim = Int(readInt32())
        let model = CompactCNN(outputDim: outDim)
        model.w1 = readFloats(model.w1.count)
        model.b1 = readFloats(model.b1.count)
        model.w2 = readFloats(model.w2.count)
        model.b2 = readFloats(model.b2.count)
        model.w3 = readFloats(model.w3.count)
        model.b3 = readFloats(model.b3.count)
        model.w4 = readFloats(model.w4.count)
        model.b4 = readFloats(model.b4.count)
        return model
    }
}

public func softmaxSlice(_ logits: [Float], start: Int, count: Int) -> (bestIndex: Int, confidence: Float) {
    var maxV: Float = -.infinity
    var bestIdx = 0
    for i in 0..<count {
        let v = logits[start + i]
        if v > maxV {
            maxV = v
            bestIdx = i
        }
    }
    var sum: Float = 0
    for i in 0..<count { sum += exp(logits[start + i] - maxV) }
    return (bestIdx, 1.0 / sum)
}
