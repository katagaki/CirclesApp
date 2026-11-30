import SwiftUI
import AXiS

struct CorporateMapView: View {

    @Environment(Database.self) var database
    @Environment(Mapper.self) var mapper
    @Environment(Unifier.self) var unifier

    @State var mapImage: UIImage?
    @State var layouts: [CorporateLayout] = []
    @State var booths: [Int: CorporateBooth] = [:]

    @AppStorage(wrappedValue: 1.0, "Map.ZoomScale") var zoomScale: Double

    var body: some View {
        Group {
            if let mapImage {
                MapScrollView(zoomScale: Binding(
                    get: { CGFloat(zoomScale) },
                    set: { zoomScale = Double($0) }
                ), onTap: {
                    unifier.closeOfflineStatus()
                }, onLongPress: { _ in
                }, content: {
                    ZStack(alignment: .topLeading) {
                        MapLayer(image: mapImage)
                        CorporateLayoutLayer(layouts: layouts) { boothID in
                            if let booth = booths[boothID] {
                                unifier.append(.corporateDetail(booth: booth))
                            }
                        }
                        CorporateFavoritesLayer(layouts: layouts)
                        CorporateVisitedLayer(layouts: layouts)
                        MapHighlightLayer()
                    }
                })
            } else {
                ProgressView()
            }
        }
        .task(id: database.corporateLoadCount) {
            await reload()
        }
    }

    func reload() async {
        mapper.popoverData = nil
        guard let area = database.corporateMaps().first?.area else {
            mapImage = nil
            layouts = []
            return
        }
        let image = await database.corporateMapImageAsync(forArea: area)
        layouts = database.corporateLayouts(inArea: area)
        booths = Dictionary(database.corporateBooths().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        if let image {
            mapper.canvasSize = image.size
        }
        withAnimation(.smooth.speed(2.0)) {
            mapImage = image
        }
        if let first = layouts.first?.rect {
            let bounds = layouts.dropFirst().reduce(first) { $0.union($1.rect) }
            mapper.scrollToPosition = CGPoint(x: bounds.midX, y: bounds.midY)
        }
    }
}
