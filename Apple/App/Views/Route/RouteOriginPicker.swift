import AXiS
import SwiftUI

struct RouteOriginPicker: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(Authenticator.self) private var authenticator
    @Environment(Database.self) private var database

    let destination: RouteDestination
    let onSelect: (CGPoint) -> Void

    @State private var mapper = Mapper()
    @State private var image: UIImage?
    @State private var layouts: [CorporateLayout] = []
    @State private var destinationFloor: Range<CGFloat>?
    @State private var isShowingDifferentFloor = false
    @State private var mapName = ""
    @State private var zoomScale: CGFloat?
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            Group {
                if let image {
                    GeometryReader { proxy in
                        let fit = min(1, proxy.size.width / image.size.width, proxy.size.height / image.size.height)
                        MapScrollView(
                            zoomScale: Binding(get: { zoomScale ?? fit }, set: { zoomScale = $0 }),
                            fittedViewport: proxy.size
                        ) {
                            ZStack(alignment: .topLeading) {
                                MapLayer(image: image)
                                if !layouts.isEmpty {
                                    CorporateLayoutLayer(layouts: layouts) { _ in }
                                        .allowsHitTesting(false)
                                }
                            }
                            .environment(mapper)
                            .contentShape(.rect)
                            .onTapGesture(count: 2) { mapper.zoomToPosition = $0 }
                            .onTapGesture { point in
                                guard CGRect(origin: .zero, size: image.size).contains(point) else { return }
                                if let destinationFloor, !destinationFloor.contains(point.y) {
                                    isShowingDifferentFloor = true
                                } else {
                                    onSelect(point)
                                }
                            }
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
            if authenticator.isUsingWithoutAccount {
                loaded = await database.mapImageAsync(named: map.filename)
            } else if let hall = ComiketHall(rawValue: map.filename) {
                loaded = await database.mapImageAsync(for: hall, on: circle.day, usingHighDefinition: true)
            } else {
                return
            }
        case .booth(let booth):
            guard let area = database.corporateMaps().first?.area else { return }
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
