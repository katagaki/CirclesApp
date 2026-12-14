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

    // Adam state
    private var m: [[Float]] = []
    private var v: [[Float]] = []
    private var step: Int = 0

    public init(outputDim: Int, seed: UInt64 = 42) {
        self.outputDim = outputDim
        var rng = SeededRNG(seed: seed)
        self.w1 = Self.kaiming(count: Self.c1 * 9, fanIn: 9, rng: &rng)
        self.b1 = [Float](repeating: 0, count: Self.c1)
        self.w2 = Self.kaiming(count: Self.c2 * Self.c1 * 9, fanIn: Self.c1 * 9, rng: &rng)
        self.b2 = [Float](repeating: 0, count: Self.c2)
        self.w3 = Self.kaiming(count: Self.fc1Out * Self.fc1In, fanIn: Self.fc1In, rng: &rng)
        self.b3 = [Float](repeating: 0, count: Self.fc1Out)
        self.w4 = Self.kaiming(count: outputDim * Self.fc1Out, fanIn: Self.fc1Out, rng: &rng)
        self.b4 = [Float](repeating: 0, count: outputDim)
        resetOptimizer()
    }

    private func resetOptimizer() {
        let sizes = [w1.count, b1.count, w2.count, b2.count, w3.count, b3.count, w4.count, b4.count]
        m = sizes.map { [Float](repeating: 0, count: $0) }
        v = sizes.map { [Float](repeating: 0, count: $0) }
        step = 0
    }

    private static func kaiming(count: Int, fanIn: Int, rng: inout SeededRNG) -> [Float] {
        let scale = sqrt(2.0 / Float(fanIn))
        return (0..<count).map { _ in rng.nextGaussian() * scale }
    }

    // MARK: - Inference

    public func predict(input: [Float]) -> [Float] {
        let cache = forwardSingle(input)
        return cache.logits
    }

    private struct ForwardCache {
        let col1: [Float]      // [9, 484]
        let conv1: [Float]     // [12, 484]
        let pool1: [Float]     // [12, 121]
        let pool1Idx: [Int]    // [12 * 121]
        let col2: [Float]      // [108, 81]
        let conv2: [Float]     // [24, 81]
        let pool2: [Float]     // [384]
        let pool2Idx: [Int]    // [384]
        let fc1: [Float]       // [96]
        let logits: [Float]    // [outputDim]
    }

    private func forwardSingle(_ input: [Float]) -> ForwardCache {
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
        let (pool1, pool1Idx) = maxPool2x2(conv1, channels: Self.c1, inH: 22, inW: 22)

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
        let (pool2, pool2Idx) = maxPool2x2(conv2, channels: Self.c2, inH: 9, inW: 9)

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

        return ForwardCache(
            col1: col1, conv1: conv1, pool1: pool1, pool1Idx: pool1Idx,
            col2: col2, conv2: conv2, pool2: pool2, pool2Idx: pool2Idx,
            fc1: fc1, logits: logits
        )
    }

    // MARK: - Training Step

    /// Trains one mini-batch given a loss+gradient closure mapping logits -> (loss, dLogits).
    public func trainBatch(
        inputs: [[Float]],
        learningRate: Float = 0.002,
        lossAndGrad: (Int, [Float]) -> (Float, [Float])
    ) -> Float {
        let batchSize = inputs.count
        guard batchSize > 0 else { return 0 }

        var gw1 = [Float](repeating: 0, count: w1.count)
        var gb1 = [Float](repeating: 0, count: b1.count)
        var gw2 = [Float](repeating: 0, count: w2.count)
        var gb2 = [Float](repeating: 0, count: b2.count)
        var gw3 = [Float](repeating: 0, count: w3.count)
        var gb3 = [Float](repeating: 0, count: b3.count)
        var gw4 = [Float](repeating: 0, count: w4.count)
        var gb4 = [Float](repeating: 0, count: b4.count)

        var totalLoss: Float = 0
        let invB = 1.0 / Float(batchSize)

        for idx in 0..<batchSize {
            let cache = forwardSingle(inputs[idx])
            let (loss, dLogits) = lossAndGrad(idx, cache.logits)
            totalLoss += loss

            // dFC2
            for o in 0..<outputDim {
                let dl = dLogits[o] * invB
                gb4[o] += dl
                let base = o * Self.fc1Out
                for h in 0..<Self.fc1Out {
                    gw4[base + h] += dl * cache.fc1[h]
                }
            }

            // dFC1
            var dFC1 = [Float](repeating: 0, count: Self.fc1Out)
            cblas_sgemv(
                CblasRowMajor, CblasTrans,
                Int32(outputDim), Int32(Self.fc1Out),
                invB, w4, Int32(Self.fc1Out), dLogits, 1, 0.0, &dFC1, 1
            )
            for i in 0..<Self.fc1Out where cache.fc1[i] <= 0 {
                dFC1[i] = 0
            }

            for h in 0..<Self.fc1Out {
                let df = dFC1[h]
                if df == 0 { continue }
                gb3[h] += df
                let base = h * Self.fc1In
                for j in 0..<Self.fc1In {
                    gw3[base + j] += df * cache.pool2[j]
                }
            }

            // dPool2 -> dConv2
            var dPool2 = [Float](repeating: 0, count: Self.fc1In)
            cblas_sgemv(
                CblasRowMajor, CblasTrans,
                Int32(Self.fc1Out), Int32(Self.fc1In),
                1.0, w3, Int32(Self.fc1In), dFC1, 1, 0.0, &dPool2, 1
            )

            var dConv2 = [Float](repeating: 0, count: Self.c2 * 81)
            for i in 0..<dPool2.count {
                let srcIdx = cache.pool2Idx[i]
                if cache.conv2[srcIdx] > 0 {
                    dConv2[srcIdx] += dPool2[i]
                }
            }

            for c in 0..<Self.c2 {
                var s: Float = 0
                let base = c * 81
                for i in 0..<81 { s += dConv2[base + i] }
                gb2[c] += s
            }
            cblas_sgemm(
                CblasRowMajor, CblasNoTrans, CblasTrans,
                Int32(Self.c2), Int32(Self.c1 * 9), 81,
                1.0, dConv2, 81, cache.col2, 81, 1.0, &gw2, Int32(Self.c1 * 9)
            )

            // dCol2 -> dPool1
            var dCol2 = [Float](repeating: 0, count: Self.c1 * 9 * 81)
            cblas_sgemm(
                CblasRowMajor, CblasTrans, CblasNoTrans,
                Int32(Self.c1 * 9), 81, Int32(Self.c2),
                1.0, w2, Int32(Self.c1 * 9), dConv2, 81, 0.0, &dCol2, 81
            )
            let dPool1 = col2im(dCol2, channels: Self.c1, height: 11, width: 11)

            // dPool1 -> dConv1
            var dConv1 = [Float](repeating: 0, count: Self.c1 * 484)
            for i in 0..<dPool1.count {
                let srcIdx = cache.pool1Idx[i]
                if cache.conv1[srcIdx] > 0 {
                    dConv1[srcIdx] += dPool1[i]
                }
            }

            for c in 0..<Self.c1 {
                var s: Float = 0
                let base = c * 484
                for i in 0..<484 { s += dConv1[base + i] }
                gb1[c] += s
            }
            cblas_sgemm(
                CblasRowMajor, CblasNoTrans, CblasTrans,
                Int32(Self.c1), 9, 484,
                1.0, dConv1, 484, cache.col1, 484, 1.0, &gw1, 9
            )
        }

        // Adam update
        step += 1
        adamUpdate(&w1, grad: gw1, slot: 0, lr: learningRate)
        adamUpdate(&b1, grad: gb1, slot: 1, lr: learningRate)
        adamUpdate(&w2, grad: gw2, slot: 2, lr: learningRate)
        adamUpdate(&b2, grad: gb2, slot: 3, lr: learningRate)
        adamUpdate(&w3, grad: gw3, slot: 4, lr: learningRate)
        adamUpdate(&b3, grad: gb3, slot: 5, lr: learningRate)
        adamUpdate(&w4, grad: gw4, slot: 6, lr: learningRate)
        adamUpdate(&b4, grad: gb4, slot: 7, lr: learningRate)

        return totalLoss * invB
    }

    private func adamUpdate(_ param: inout [Float], grad: [Float], slot: Int, lr: Float) {
        let beta1: Float = 0.9
        let beta2: Float = 0.999
        let eps: Float = 1e-8
        let bc1 = 1.0 - pow(beta1, Float(step))
        let bc2 = 1.0 - pow(beta2, Float(step))
        let stepSize = lr * sqrt(bc2) / bc1

        for i in 0..<param.count {
            let g = grad[i]
            let mNew = beta1 * m[slot][i] + (1 - beta1) * g
            let vNew = beta2 * v[slot][i] + (1 - beta2) * g * g
            m[slot][i] = mNew
            v[slot][i] = vNew
            param[i] -= stepSize * mNew / (sqrt(vNew) + eps)
        }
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

    private func col2im(_ col: [Float], channels: Int, height: Int, width: Int) -> [Float] {
        let outH = height - 2
        let outW = width - 2
        let cols = outH * outW
        var out = [Float](repeating: 0, count: channels * height * width)
        for c in 0..<channels {
            let outBase = c * height * width
            for ky in 0..<3 {
                for kx in 0..<3 {
                    let rowBase = (c * 9 + ky * 3 + kx) * cols
                    for oy in 0..<outH {
                        let dstRow = outBase + (oy + ky) * width + kx
                        let srcRow = rowBase + oy * outW
                        for ox in 0..<outW {
                            out[dstRow + ox] += col[srcRow + ox]
                        }
                    }
                }
            }
        }
        return out
    }

    private func maxPool2x2(_ input: [Float], channels: Int, inH: Int, inW: Int) -> ([Float], [Int]) {
        let outH = inH / 2
        let outW = inW / 2
        var out = [Float](repeating: 0, count: channels * outH * outW)
        var idxOut = [Int](repeating: 0, count: channels * outH * outW)
        for c in 0..<channels {
            let inBase = c * inH * inW
            let outBase = c * outH * outW
            for oy in 0..<outH {
                for ox in 0..<outW {
                    let r0 = inBase + (oy * 2) * inW + (ox * 2)
                    let r1 = r0 + inW
                    let i0 = r0, i1 = r0 + 1, i2 = r1, i3 = r1 + 1
                    var bestVal = input[i0]
                    var bestIdx = i0
                    if input[i1] > bestVal { bestVal = input[i1]; bestIdx = i1 }
                    if input[i2] > bestVal { bestVal = input[i2]; bestIdx = i2 }
                    if input[i3] > bestVal { bestVal = input[i3]; bestIdx = i3 }
                    let dst = outBase + oy * outW + ox
                    out[dst] = bestVal
                    idxOut[dst] = bestIdx
                }
            }
        }
        return (out, idxOut)
    }

    // MARK: - Persistence

    public func save(to url: URL) throws {
        var data = Data()
        var outDim32 = Int32(outputDim)
        data.append(Data(bytes: &outDim32, count: 4))
        for arr in [w1, b1, w2, b2, w3, b3, w4, b4] {
            arr.withUnsafeBufferPointer { ptr in
                data.append(UnsafeBufferPointer(start: UnsafeRawPointer(ptr.baseAddress!).assumingMemoryBound(to: UInt8.self), count: ptr.count * 4))
            }
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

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

public func softmaxCrossEntropy(logits: [Float], start: Int, count: Int, target: Int) -> (Float, [Float]) {
    var maxV: Float = -.infinity
    for i in 0..<count {
        let v = logits[start + i]
        if v > maxV { maxV = v }
    }
    var probs = [Float](repeating: 0, count: count)
    var sum: Float = 0
    for i in 0..<count {
        let e = exp(logits[start + i] - maxV)
        probs[i] = e
        sum += e
    }
    for i in 0..<count { probs[i] /= sum }
    let loss = -log(max(probs[target], 1e-7))
    probs[target] -= 1.0
    return (loss, probs)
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

public struct SeededRNG: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { self.state = seed == 0 ? 1 : seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    public mutating func nextFloat() -> Float {
        Float(next() & 0xFFFFFF) / Float(0x1000000)
    }
    public mutating func nextGaussian() -> Float {
        let u1 = max(1e-6, nextFloat())
        let u2 = nextFloat()
        return sqrt(-2.0 * log(u1)) * cos(2.0 * .pi * u2)
    }
}
