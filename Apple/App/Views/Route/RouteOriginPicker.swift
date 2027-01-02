import AXiS
import SwiftUI

struct RouteOriginPicker: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(Authenticator.self) private var authenticator
    @Environment(Database.self) private var database
    @Environment(UserSelections.self) private var selections
    @AppStorage("Map.ZoomScale") private var mapZoomScale = 1.0

    let destination: RouteDestination
    let sourceViewport: MapViewport?
    let onSelect: (CGPoint) -> Void

    @State private var mapper = Mapper()
    @State private var image: UIImage?
    @State private var layouts: [CorporateLayout] = []
    @State private var destinationFloor: Range<CGFloat>?
    @State private var isShowingDifferentFloor = false
    @State private var mapName = ""
    @State private var zoomScale: CGFloat?
    @State private var initialViewport: MapViewport?
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            Group {
                if let image {
                    GeometryReader { proxy in
                        let fit = min(1, proxy.size.width / image.size.width, proxy.size.height / image.size.height)
                        let initialZoom = initialViewport.map { $0.scaledWidth / image.size.width } ?? fit
                        MapScrollView(
                            zoomScale: Binding(get: { zoomScale ?? initialZoom }, set: { zoomScale = $0 }),
                            fittedViewport: proxy.size,
                            initialViewport: initialViewport,
                            onTap: selectOrigin
                        ) {
                            ZStack(alignment: .topLeading) {
                                MapLayer(image: image)
                                if !layouts.isEmpty {
                                    CorporateLayoutLayer(layouts: layouts) { _ in }
                                        .allowsHitTesting(false)
                                }
                            }
                            .environment(mapper)
                        }
                        .environment(mapper)
                        .clipped()
                    }
                } else if isLoading {
                    ProgressView()
                } else {
                    ContentUnavailableView("Route.GoHere.MapUnavailable", systemImage: "map")
                }
            }
            .navigationTitle("Route.GoHere.ChooseOrigin")
            .navigationSubtitle(subtitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
            }
        }
        .alert("Route.GoHere.DifferentFloor", isPresented: $isShowingDifferentFloor) {
            Button(role: .confirm) {}
        }
        .task(id: destination) { await loadMap() }
    }

    private func selectOrigin(_ point: CGPoint) {
        guard let image, CGRect(origin: .zero, size: image.size).contains(point) else { return }
        if let destinationFloor, !destinationFloor.contains(point.y) {
            isShowingDifferentFloor = true
            return
        }
        if let initialViewport, let zoomScale {
            let scale = zoomScale * image.size.width / initialViewport.canvasWidth
            mapZoomScale = min(3, max(0.25, scale))
        }
        onSelect(point)
    }

    private var subtitle: String {
        let target: String
        switch destination {
        case .circle(let circle):
            target = [circle.spaceName(), circle.circleName].compactMap { $0 }.joined(separator: " ")
        case .booth(let booth):
            target = "\(booth.boothNumber) \(booth.name)"
        }
        return [mapName, target].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func loadMap() async {
        defer { isLoading = false }
        let loaded: UIImage?
        switch destination {
        case .circle(let circle):
            let fetcher = DataFetcher(database: database.getTextDatabase())
            guard let mapID = await fetcher.mapID(forBlock: circle.blockID),
                  let map = database.maps().first(where: { $0.id == mapID }) else { return }
            mapName = map.name
            if !selections.isCorporate, selections.map == map, selections.date?.id == circle.day {
                initialViewport = sourceViewport
            }
            if authenticator.isUsingWithoutAccount {
                loaded = await database.mapImageAsync(named: map.filename)
            } else if let hall = ComiketHall(rawValue: map.filename) {
                loaded = await database.mapImageAsync(for: hall, on: circle.day, usingHighDefinition: true)
            } else {
                return
            }
        case .booth(let booth):
            guard let area = database.corporateMaps().first?.area else { return }
            if selections.isCorporate { initialViewport = sourceViewport }
            mapName = String(localized: "Shared.Building.Corporate")
            layouts = database.corporateLayouts(inArea: area)
            guard let target = layouts.first(where: { $0.boothID == booth.id }) else { return }
            destinationFloor = WalkableMap.corporateFloors(for: layouts.map(\.rect))
                .first { $0.contains(target.rect.midY) }
            loaded = await database.corporateMapImageAsync(forArea: area)
        }
        guard !Task.isCancelled, let loaded else { return }
        mapper.canvasSize = loaded.size
        image = loaded
    }
}
