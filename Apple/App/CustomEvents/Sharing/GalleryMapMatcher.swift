import CoreGraphics
import Foundation
import UIKit

/// Finds which published maps the user's own files show, and sizes them so the areas line up.
struct GalleryMapMatcher: Sendable {

    enum Source: Sendable {
        case file(URL)
        case image(Data)
    }

    static let maxPages = 48

    let maps: [SharedMapManifest.Map]

    /// Map images by map ID, as PNG.
    @concurrent
    func match(_ sources: [Source]) async -> [Int: Data] {
        var matches: [Int: (similarity: Double, image: Data)] = [:]
        for source in sources {
            var scopedURL: URL?
            if case .file(let url) = source, url.startAccessingSecurityScopedResource() { scopedURL = url }
            defer { scopedURL?.stopAccessingSecurityScopedResource() }
            for index in 0..<Self.pageCount(of: source) {
                guard !Task.isCancelled else { return [:] }
                autoreleasepool {
                    guard let page = Self.page(index, of: source), let best = bestMap(for: page),
                          best.similarity > matches[best.map.id]?.similarity ?? 0.0,
                          let image = CustomEventDatabaseBuilder.renderOpaquePNG(
                              cgImage: page, width: best.map.width, height: best.map.height
                          ) else { return }
                    matches[best.map.id] = (best.similarity, image)
                }
            }
        }
        return matches.mapValues(\.image)
    }

    private func bestMap(for page: CGImage) -> (map: SharedMapManifest.Map, similarity: Double)? {
        guard let fingerprint = MapFingerprint(page) else { return nil }
        let ratio = Double(page.width) / Double(page.height)
        return maps
            .filter { abs(ratio * Double($0.height) / Double($0.width) - 1.0) < 0.01 }
            .compactMap { map in
                map.fingerprint.flatMap(MapFingerprint.init(encoded:)).map { (map, $0.similarity(to: fingerprint)) }
            }
            .filter { $0.1 >= MapFingerprint.minimumSimilarity }
            .max { $0.1 < $1.1 }
    }

    private static func pageCount(of source: Source) -> Int {
        guard case .file(let url) = source, url.isPDF else { return 1 }
        return min(VectorPDFDetector.pageCount(url: url), maxPages)
    }

    private static func page(_ index: Int, of source: Source) -> CGImage? {
        switch source {
        case .file(let url) where url.isPDF:
            guard let scale = VectorPDFDetector.largeScale(url: url, pageIndex: index) else { return nil }
            return VectorPDFDetector.renderPage(url: url, pageIndex: index, scale: scale)
        case .file(let url):
            return (try? Data(contentsOf: url)).flatMap { page(index, of: .image($0)) }
        case .image(let data):
            return UIImage(data: data).flatMap(SpaceDetectionEngine.normalizedCGImage)
        }
    }
}

private extension URL {

    var isPDF: Bool { pathExtension.lowercased() == "pdf" }
}
