import CoreGraphics
import Foundation

enum GeneralMapDetector {

    struct Page {
        let image: CGImage
        let pdf: (url: URL, index: Int, scale: CGFloat)?

        init(image: CGImage) {
            self.image = image
            pdf = nil
        }

        init?(pdf url: URL, index: Int) {
            guard let scale = VectorPDFDetector.largeScale(url: url, pageIndex: index),
                  let image = VectorPDFDetector.renderPage(url: url, pageIndex: index, scale: scale) else { return nil }
            self.image = image
            pdf = (url, index, scale)
        }
    }

    static let minimumScore: Float = 0.5

    static func findAreas(in image: CGImage) -> [CGRect] {
        TiledAreaDetector.shared?.detect(in: image, minimumScore: minimumScore).map(\.rect) ?? []
    }

    static func read(_ page: Page, areas: [CGRect], sourceName: String) -> DetectionResult {
        let start = CFAbsoluteTimeGetCurrent()
        let texts = areas.isEmpty ? [] : readText(on: page, areas: areas)
        let named = name(areas, using: MapTextIndex(texts: texts, areas: areas))
        return DetectionResult(
            sourceName: sourceName,
            modeUsed: page.pdf == nil ? .raster : .vectorPDF,
            pageIndex: page.pdf?.index ?? 0,
            pageCount: 1,
            imageWidth: page.image.width,
            imageHeight: page.image.height,
            modalCellSize: .zero,
            cells: named.enumerated().map { $0.element.cell(id: $0.offset) },
            islands: [],
            textObservations: texts,
            diagnostics: [],
            elapsedMs: (CFAbsoluteTimeGetCurrent() - start) * 1000,
            kind: .general
        )
    }

    private static func name(_ rects: [CGRect], using index: MapTextIndex) -> [MapArea] {
        let read = rects.map { rect in
            let inner = rects.filter { rect.contains($0.center) && $0.area < rect.area * 0.7 }
            let text = index.read(rect, inner: inner)
            return MapArea(rect: rect, code: text.code, name: text.name)
        }
        return MapAreaNumberer.complete(read).map { area in
            var area = area
            let names = index.listed(area.code)
            if area.name.isEmpty, names.count == 1 { area.name = names[0] }
            return area
        }
    }

    private static func readText(on page: Page, areas: [CGRect]) -> [TextObservation] {
        let known = page.pdf.map {
            VectorPDFDetector.readText(url: $0.url, pageIndex: $0.index, scale: $0.scale)
        } ?? []
        let texts = MapTextReader.read(page.image, adding: known)
        let limit = CGFloat(page.image.width) / 8
        let unread = areas.filter { area in
            max(area.width, area.height) < limit && !texts.contains {
                area.contains($0.rect.center) && $0.rect.width < area.width * 1.35
            }
        }
        guard !unread.isEmpty else { return texts }
        let detailScale: CGFloat = 2.5
        if let pdf = page.pdf, let detail = VectorPDFDetector.renderPage(
            url: pdf.url, pageIndex: pdf.index, scale: pdf.scale * detailScale
        ) {
            return texts + EnlargedAreaReader(image: detail, imageScale: detailScale).read(unread)
        }
        return texts + EnlargedAreaReader(image: page.image).read(unread)
    }
}
