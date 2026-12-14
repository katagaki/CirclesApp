// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MapSpaceDetectorPoC",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "DetectorCore", targets: ["DetectorCore"]),
        .executable(name: "MapSpaceDetectorApp", targets: ["MapSpaceDetectorApp"]),
        .executable(name: "detector-cli", targets: ["DetectorCLI"]),
        .executable(name: "train-models", targets: ["TrainModels"])
    ],
    targets: [
        .target(
            name: "DetectorCore",
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .executableTarget(
            name: "MapSpaceDetectorApp",
            dependencies: ["DetectorCore"]
        ),
        .executableTarget(
            name: "DetectorCLI",
            dependencies: ["DetectorCore"]
        ),
        .executableTarget(
            name: "TrainModels",
            dependencies: ["DetectorCore"]
        ),
        .testTarget(
            name: "DetectorCoreTests",
            dependencies: ["DetectorCore"]
        )
    ]
)
