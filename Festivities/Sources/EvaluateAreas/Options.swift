import CoreML
import Foundation

struct Options {

    var data = URL(fileURLWithPath: "Data", isDirectory: true)
    var models = URL(fileURLWithPath: "Output", isDirectory: true)
    var model: URL?
    var output = URL(fileURLWithPath: "Output/detections.json")
    var units: MLComputeUnits = .all
    var runs = 0

    init(_ arguments: ArraySlice<String>) {
        var arguments = arguments
        while let flag = arguments.popFirst() {
            guard let value = arguments.popFirst() else { Self.fail("Missing value for \(flag)") }
            switch flag {
            case "--data": data = URL(fileURLWithPath: value, isDirectory: true)
            case "--models": models = URL(fileURLWithPath: value, isDirectory: true)
            case "--model": model = URL(fileURLWithPath: value)
            case "--output": output = URL(fileURLWithPath: value)
            case "--runs": runs = Int(value) ?? 0
            case "--units":
                guard let known = ["all": MLComputeUnits.all, "ane": .cpuAndNeuralEngine, "gpu": .cpuAndGPU][value] else {
                    Self.fail("--units takes all, ane or gpu")
                }
                units = known
            default: Self.fail("Unknown option \(flag)")
            }
        }
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
        exit(2)
    }
}
