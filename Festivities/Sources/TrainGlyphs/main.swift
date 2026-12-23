import GlyphModels
import Foundation

@main
struct TrainModels {
    static func main() throws {
        let modelsDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Output", isDirectory: true)
        try FileManager.default.createDirectory(at: modelsDir, withIntermediateDirectories: true)

        print("=== 1. Generating synthetic space-number dataset ===")
        let t0 = CFAbsoluteTimeGetCurrent()
        let trainNums = SyntheticGlyphDataset.generateNumberSamples(count: 10_000, seed: 101)
        let valNums = SyntheticGlyphDataset.generateNumberSamples(count: 1_000, seed: 999)
        print(String(format: "Generated 11,000 number samples in %.1fs", CFAbsoluteTimeGetCurrent() - t0))

        let numModel = CompactCNN(outputDim: 34, seed: 42)
        let batchSize = 64
        let numEpochs = 12
        var rng = SeededRNG(seed: 777)

        for epoch in 1...numEpochs {
            let order = (0..<trainNums.count).shuffled(using: &rng)
            var epochLoss: Float = 0
            var batches = 0
            let lr: Float = epoch <= 8 ? 0.0025 : 0.0008

            var idx = 0
            while idx < order.count {
                let end = min(idx + batchSize, order.count)
                let slice = order[idx..<end]
                let inputs = slice.map { trainNums[$0].pixels }
                let targets = slice.map { trainNums[$0] }

                let loss = numModel.trainBatch(inputs: inputs, learningRate: lr) { i, logits in
                    let t = targets[i]
                    var grad = [Float](repeating: 0, count: 34)
                    let (lLen, gLen) = softmaxCrossEntropy(logits: logits, start: 0, count: 4, target: t.lengthClass)
                    for k in 0..<4 { grad[k] = gLen[k] }
                    var total = lLen

                    if t.lengthClass >= 1 {
                        let (l0, g0) = softmaxCrossEntropy(logits: logits, start: 4, count: 10, target: t.d0)
                        for k in 0..<10 { grad[4 + k] = g0[k] }
                        total += l0
                    }
                    if t.lengthClass >= 2 {
                        let (l1, g1) = softmaxCrossEntropy(logits: logits, start: 14, count: 10, target: t.d1)
                        for k in 0..<10 { grad[14 + k] = g1[k] }
                        total += l1
                    }
                    if t.lengthClass >= 3 {
                        let (l2, g2) = softmaxCrossEntropy(logits: logits, start: 24, count: 10, target: t.d2)
                        for k in 0..<10 { grad[24 + k] = g2[k] }
                        total += l2
                    }
                    return (total, grad)
                }
                epochLoss += loss
                batches += 1
                idx = end
            }

            if epoch == 1 || epoch % 3 == 0 || epoch == numEpochs {
                let acc = evalNumbers(model: numModel, samples: valNums)
                print(String(format: "  [NumberCNN] Epoch %2d/%d  loss=%.4f  val_exact_acc=%.1f%%", epoch, numEpochs, epochLoss / Float(batches), acc * 100))
            }
        }

        let numURL = modelsDir.appendingPathComponent("number-cnn.bin")
        try numModel.save(to: numURL)
        print("Saved NumberCNN -> \(numURL.path)")

        print("\n=== 2. Generating synthetic block-letter dataset ===")
        let t1 = CFAbsoluteTimeGetCurrent()
        let trainBlocks = SyntheticGlyphDataset.generateBlockSamples(perClass: 40, seed: 202)
        let valBlocks = SyntheticGlyphDataset.generateBlockSamples(perClass: 6, seed: 888)
        let numBlockClasses = GlyphVocabulary.blockClasses.count
        print(String(format: "Generated %d train + %d val block samples (%d classes) in %.1fs", trainBlocks.count, valBlocks.count, numBlockClasses, CFAbsoluteTimeGetCurrent() - t1))

        let blkModel = CompactCNN(outputDim: numBlockClasses, seed: 99)
        let blkEpochs = 14

        for epoch in 1...blkEpochs {
            let order = (0..<trainBlocks.count).shuffled(using: &rng)
            var epochLoss: Float = 0
            var batches = 0
            let lr: Float = epoch <= 10 ? 0.0025 : 0.0008

            var idx = 0
            while idx < order.count {
                let end = min(idx + batchSize, order.count)
                let slice = order[idx..<end]
                let inputs = slice.map { trainBlocks[$0].pixels }
                let targets = slice.map { trainBlocks[$0].classIndex }

                let loss = blkModel.trainBatch(inputs: inputs, learningRate: lr) { i, logits in
                    softmaxCrossEntropy(logits: logits, start: 0, count: numBlockClasses, target: targets[i])
                }
                epochLoss += loss
                batches += 1
                idx = end
            }

            if epoch == 1 || epoch % 3 == 0 || epoch == blkEpochs {
                let acc = evalBlocks(model: blkModel, samples: valBlocks, numClasses: numBlockClasses)
                print(String(format: "  [BlockCNN]  Epoch %2d/%d  loss=%.4f  val_acc=%.1f%%", epoch, blkEpochs, epochLoss / Float(batches), acc * 100))
            }
        }

        let blkURL = modelsDir.appendingPathComponent("block-cnn.bin")
        try blkModel.save(to: blkURL)
        print("Saved BlockCNN -> \(blkURL.path)")
    }

    private static func evalNumbers(model: CompactCNN, samples: [NumberSample]) -> Float {
        var correct = 0
        for s in samples {
            let logits = model.predict(input: s.pixels)
            let len = softmaxSlice(logits, start: 0, count: 4).bestIndex
            guard len == s.lengthClass else { continue }
            if len == 0 { correct += 1; continue }
            let d0 = softmaxSlice(logits, start: 4, count: 10).bestIndex
            if len == 1 { if d0 == s.d0 { correct += 1 }; continue }
            let d1 = softmaxSlice(logits, start: 14, count: 10).bestIndex
            if len == 2 { if d0 == s.d0 && d1 == s.d1 { correct += 1 }; continue }
            let d2 = softmaxSlice(logits, start: 24, count: 10).bestIndex
            if d0 == s.d0 && d1 == s.d1 && d2 == s.d2 { correct += 1 }
        }
        return Float(correct) / Float(max(1, samples.count))
    }

    private static func evalBlocks(model: CompactCNN, samples: [BlockSample], numClasses: Int) -> Float {
        var correct = 0
        for s in samples {
            let logits = model.predict(input: s.pixels)
            let pred = softmaxSlice(logits, start: 0, count: numClasses).bestIndex
            if pred == s.classIndex { correct += 1 }
        }
        return Float(correct) / Float(max(1, samples.count))
    }
}
