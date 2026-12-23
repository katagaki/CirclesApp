import CoreGraphics
import UIKit

struct MapImportDraftPage: Identifiable {

    struct Reading: Sendable {
        var detection: DetectionResult
        let image: CGImage
        let thumbnail: UIImage
        var supportsSubspaces: Bool

        var looksLikeMap: Bool {
            detection.kind == .doujin ? !detection.cells.isEmpty : detection.cells.count >= 5
        }
    }

    let id = UUID()
    let pageNumber: Int
    let source: MapDetector.Source
    private(set) var kind: MapKind
    private var readings: [MapKind: Reading]
    private var current: Reading
    var isIncluded: Bool
    var isDetecting = false
    var dayNumber = 1
    var hallName: String

    init(pageNumber: Int, source: MapDetector.Source, reading: Reading, isIncluded: Bool, hallName: String) {
        self.pageNumber = pageNumber
        self.source = source
        kind = reading.detection.kind
        readings = [:]
        current = reading
        self.isIncluded = isIncluded
        self.hallName = hallName
    }

    var cgImage: CGImage { current.image }
    var thumbnail: UIImage { current.thumbnail }

    var detection: DetectionResult {
        get { current.detection }
        set { current.detection = newValue }
    }

    var supportsSubspaces: Bool {
        get { current.supportsSubspaces }
        set { current.supportsSubspaces = newValue }
    }

    mutating func show(_ kind: MapKind) -> Bool {
        guard let reading = readings[kind] else { return false }
        show(reading, as: kind)
        return true
    }

    mutating func show(_ reading: Reading, as kind: MapKind) {
        readings[self.kind] = current
        readings[kind] = nil
        current = reading
        self.kind = kind
    }
}

extension MapImportDraftPage.Reading {

    static func detect(_ source: MapDetector.Source, as kind: MapKind? = nil) async -> Self? {
        await Task.detached(priority: .userInitiated) {
            var scopedURL: URL?
            if case .file(let url, _) = source, url.startAccessingSecurityScopedResource() { scopedURL = url }
            defer { scopedURL?.stopAccessingSecurityScopedResource() }
            return MapDetector.detect(source, as: kind).map { detection, image in
                Self(
                    detection: detection,
                    image: image,
                    thumbnail: makeThumbnail(from: image),
                    supportsSubspaces: guessSupportsSubspaces(detection)
                )
            }
        }.value
    }

    private static func guessSupportsSubspaces(_ detection: DetectionResult) -> Bool {
        // Bunfuri-style maps have 3-digit numbers and no a/b split.
        detection.kind == .doujin && detection.cells.compactMap(\.spaceNumber).max() ?? 0 <= 60
    }

    private static func makeThumbnail(from image: CGImage) -> UIImage {
        let scale = min(1, 180 / CGFloat(max(image.width, image.height, 1)))
        let size = CGSize(
            width: max(1, (CGFloat(image.width) * scale).rounded()),
            height: max(1, (CGFloat(image.height) * scale).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIImage(cgImage: image).draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
