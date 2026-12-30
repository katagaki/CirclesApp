import SwiftUI
import AXiS

struct CorporateMapView: View {

    @Environment(Database.self) var database
    @Environment(Events.self) var planner
    @Environment(Favorites.self) var favorites
    @Environment(Mapper.self) var mapper
    @Environment(Navigator.self) var navigator
    @Environment(Unifier.self) var unifier

    @State var mapImage: UIImage?
    @State var layouts: [CorporateLayout] = []
    @State var booths: [Int: CorporateBooth] = [:]

    @AppStorage(wrappedValue: 1.0, "Map.ZoomScale") var zoomScale: Double

    var routeSpaceSize: Int {
        Int(Navigator.planningSpaceSize)
    }

    var canShowRouteOptions: Bool {
        navigator.isActive || !favorites.corporateItems.isEmpty
    }

    var body: some View {
        Group {
            if let mapImage {
                MapScrollView(zoomScale: Binding(
                    get: { CGFloat(zoomScale) },
                    set: { zoomScale = Double($0) }
                ), onTap: {
                    unifier.closeOfflineStatus()
                }, onLongPress: { location in
                    guard canShowRouteOptions else { return }
                    navigator.hold(location, spaceSize: Navigator.planningSpaceSize)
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
                        MapRouteLayer(spaceSize: routeSpaceSize)
                        MapHighlightLayer()
                        MapRouteHoldLayer(spaceSize: routeSpaceSize)
                    }
                })
                .ignoresSafeArea(.all, edges: unifier.displayMode == .sheet ? .top : [])
                .overlay {
                    MapGestureGuide(canShowRouteOptions: canShowRouteOptions)
                }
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
        let loadedLayouts = database.corporateLayouts(inArea: area)
        let loadedBooths = database.corporateBooths()
        layouts = loadedLayouts
        booths = Dictionary(loadedBooths.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        if let image {
            mapper.canvasSize = image.size
        }
        withAnimation(.smooth.speed(2.0)) {
            mapImage = image
        }
        if let first = loadedLayouts.first?.rect {
            let bounds = loadedLayouts.dropFirst().reduce(first) { $0.union($1.rect) }
            mapper.scrollToPosition = CGPoint(x: bounds.midX, y: bounds.midY)
        }
        navigator.loadCorporateMap(
            eventNumber: planner.activeEventNumber,
            area: area,
            layouts: loadedLayouts,
            booths: loadedBooths,
            database: database
        )
        navigator.resumeCorporate(
            eventNumber: planner.activeEventNumber,
            area: area,
            mapName: String(localized: "Shared.Building.Corporate"),
            booths: loadedBooths,
            layouts: loadedLayouts,
            database: database
        )
    }
}
