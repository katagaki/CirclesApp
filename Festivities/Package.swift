// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Festivities",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "GlyphModels"),
        .executableTarget(name: "EvaluateAreas", path: "Sources", sources: ["AreaDetection", "EvaluateAreas"]),
        .executableTarget(name: "TrainGlyphs", dependencies: ["GlyphModels"])
    ]
)
