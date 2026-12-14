import DetectorCore
import Foundation
import Testing

@Test func detectsSyntheticVectorPDF() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("test-comitia-\(UUID().uuidString).pdf")
    defer { try? FileManager.default.removeItem(at: url) }
    try SyntheticMapGenerator.generatePDF(to: url)

    var config = DetectionConfig()
    config.mode = .vectorPDF
    let output = try #require(SpaceDetectionEngine.detect(url: url, config: config))
    let result = output.0

    // 4 islands * 20 + 1 wall * 12 = 92 spaces
    #expect(result.cells.count == 92)
    #expect(result.islands.count == 5)
    let verified = result.cells.filter { $0.confidence == .verified }
    #expect(verified.count == 92)

    let codes = Set(result.cells.compactMap(\.displayCode))
    #expect(codes.contains("あ01"))
    #expect(codes.contains("あ20"))
    #expect(codes.contains("え15"))
    #expect(codes.contains("A01"))
    #expect(codes.contains("A12"))
}

@Test func detectsSyntheticRasterPNGAndExportsSQLite() throws {
    let pngURL = FileManager.default.temporaryDirectory.appendingPathComponent("test-comitia-\(UUID().uuidString).png")
    let dbURL = FileManager.default.temporaryDirectory.appendingPathComponent("test-axis-\(UUID().uuidString).db")
    defer {
        try? FileManager.default.removeItem(at: pngURL)
        try? FileManager.default.removeItem(at: dbURL)
    }
    try SyntheticMapGenerator.generatePNG(to: pngURL)

    var config = DetectionConfig()
    config.mode = .raster
    let output = try #require(SpaceDetectionEngine.detect(url: pngURL, config: config))
    let result = output.0

    #expect(result.cells.count == 92)
    #expect(result.islands.count == 5)

    try AXiSExporter.exportSQLite(result: result, to: dbURL)
    #expect(FileManager.default.fileExists(atPath: dbURL.path))
}
