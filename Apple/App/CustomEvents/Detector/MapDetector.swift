import CoreGraphics
import Foundation
import UIKit

enum MapDetector {

    enum Source: Sendable {
        case file(URL, pageIndex: Int)
        case photo(Data)
    }

    private static let doujinSpaceCount = 130

    static func detect(_ source: Source, as kind: MapKind? = nil) -> (DetectionResult, CGImage)? {
        guard kind != .general else { return detectGeneral(source) }
        guard let doujin = detectDoujin(source) else { return nil }
        if kind == .doujin || doujin.0.cells.count >= doujinSpaceCount { return doujin }
        guard let general = detectGeneral(source), !general.0.cells.isEmpty else { return doujin }
        return general
    }

    private static func detectDoujin(_ source: Source) -> (DetectionResult, CGImage)? {
        switch source {
        case .file(let url, let pageIndex):
            var config = DetectionConfig()
            config.pageIndex = pageIndex
            return SpaceDetectionEngine.detect(url: url, config: config)
        case .photo(let data):
            return UIImage(data: data).flatMap(SpaceDetectionEngine.normalizedCGImage).map {
                SpaceDetectionEngine.detect(cgImage: $0, sourceName: "Photo", config: DetectionConfig())
            }
        }
    }

    private static func detectGeneral(_ source: Source) -> (DetectionResult, CGImage)? {
        guard let page = page(from: source) else { return nil }
        let areas = GeneralMapDetector.findAreas(in: page.image)
        let name = if case .file(let url, _) = source { url.lastPathComponent } else { "Photo" }
        return (GeneralMapDetector.read(page, areas: areas, sourceName: name), page.image)
    }

    private static func page(from source: Source) -> GeneralMapDetector.Page? {
        switch source {
        case .file(let url, let pageIndex) where url.pathExtension.lowercased() == "pdf":
            return GeneralMapDetector.Page(pdf: url, index: pageIndex)
        case .file(let url, _):
            guard let data = try? Data(contentsOf: url) else { return nil }
            return page(from: .photo(data))
        case .photo(let data):
            return UIImage(data: data).flatMap(SpaceDetectionEngine.normalizedCGImage).map {
                GeneralMapDetector.Page(image: $0)
            }
        }
    }
}
