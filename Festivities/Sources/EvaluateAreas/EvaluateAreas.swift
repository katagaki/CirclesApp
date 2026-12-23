import CoreML
import Foundation

@main
struct EvaluateAreas {

    static func main() async throws {
        let options = Options(CommandLine.arguments.dropFirst())
        let dataset = try Dataset(directory: options.data)
        var detections: [String: [[Double]]] = [:]
        var times: [Double] = []

        for (fold, entries) in Dictionary(grouping: dataset.entries, by: \.value.fold).sorted(by: { $0.key < $1.key }) {
            let package = options.model ?? options.models.appending(path: "AreaDetector-\(fold).mlpackage")
            let compiled = try await MLModel.compileModel(at: package)
            defer { try? FileManager.default.removeItem(at: compiled) }
            let detector = try TiledAreaDetector(modelURL: compiled, computeUnits: options.units)

            for name in entries.map(\.key).sorted() {
                for format in ["pdf", "png"] {
                    let key = "\(format)-\(name)"
                    guard let image = dataset.image(named: key) else {
                        print("Missing image: \(key)")
                        continue
                    }
                    let scale = 1000 / Double(image.width)
                    detections[key] = detector.detect(in: image, minimumScore: 0.3).map {
                        [$0.rect.minX, $0.rect.minY, $0.rect.width, $0.rect.height].map { $0 * scale } + [Double($0.score)]
                    }
                    for _ in 0..<options.runs {
                        let start = ContinuousClock.now
                        _ = detector.detect(in: image, minimumScore: 0.3)
                        times.append(start.duration(to: .now) / .milliseconds(1))
                    }
                }
            }
        }

        let output = options.output
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: detections, options: .sortedKeys).write(to: output)
        print("Wrote \(detections.count) images to \(output.path)")
        if !times.isEmpty {
            times.sort()
            let median = times[times.count / 2], slowest = times[times.count * 95 / 100]
            print(String(format: "Time per image: median %.1f ms, 95th percentile %.1f ms", median, slowest))
        }
    }
}
