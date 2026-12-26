import SwiftData
import SwiftUI
import AXiS

struct MapVisitedLayer: View {

    @Environment(\.colorScheme) var colorScheme
    @Environment(Database.self) var database
    @Environment(Events.self) var planner
    @Environment(Favorites.self) var favorites
    @Environment(Mapper.self) var mapper
    @Environment(Navigator.self) var navigator

    @Query var visits: [CirclesVisitEntry]

    @State var favoritePath: Path = Path()
    @State var plainPath: Path = Path()

    @AppStorage(wrappedValue: true, "Customization.UseDarkModeMaps") var useDarkModeMaps: Bool

    let spaceSize: Int

    var isMapInverted: Bool {
        useDarkModeMaps && colorScheme == .dark
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            favoritePath
                .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .shadow(color: .black, radius: 2)
            plainPath
                .stroke(isMapInverted ? .black : .white,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            plainPath
                .stroke(isMapInverted ? .white : .black,
                        style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .frame(width: mapper.canvasSize.width, height: mapper.canvasSize.height)
        .allowsHitTesting(false)
        .task {
            await reloadVisits()
        }
        .onChange(of: mapper.layouts) {
            Task.detached {
                await reloadVisits()
            }
        }
        .onChange(of: visits) {
            Task.detached {
                await reloadVisits()
            }
        }
        .onChange(of: favorites.items) {
            Task.detached {
                await reloadVisits()
            }
        }
        .onChange(of: routeStopIDs) {
            Task.detached {
                await reloadVisits()
            }
        }
    }

    /// A route's own badges tick off the stops it has passed, so the map leaves those
    /// spaces alone while the route is up rather than ticking them twice.
    var routeStopIDs: Set<Int> {
        Set(navigator.route?.stops.map(\.id) ?? [])
    }

    func reloadVisits() async {
        let actor = DataFetcher(database: database.getTextDatabase())

        let currentEventNumber = planner.activeEventNumber
        let validVisits = visits.filter { $0.eventNumber == currentEventNumber }
        let circleIDs = validVisits.map { $0.circleID }

        if circleIDs.isEmpty {
            withAnimation {
                self.favoritePath = Path()
                self.plainPath = Path()
            }
            return
        }

        let webCatalogIDs = await actor.webCatalogIDs(forCircleIDs: circleIDs)
        let visitedWCIDSet = Set(webCatalogIDs).subtracting(await MainActor.run { routeStopIDs })
        let favoriteWCIDSet = Set(await MainActor.run { favorites.wcIDMappedItems?.keys.map { $0 } ?? [] })

        let allLayoutWCIDs = Array(Set(mapper.layouts.values.flatMap { $0 }))
        let spaceNumberSuffixes = await actor.spaceNumberSuffixes(forWebCatalogIDs: allLayoutWCIDs)

        let customSpaceSize = await MainActor.run { mapper.customSpaceSize }
        let customSpaceSizes = await MainActor.run { mapper.customSpaceSizes }

        var newFavoritePath = Path()
        var newPlainPath = Path()

        for (layout, layoutWCIDs) in mapper.layouts {
            let orderedIDs = layout.ordered(layoutWCIDs, suffixes: spaceNumberSuffixes)

            let count = orderedIDs.count
            guard count > 0 else { continue }

            for (index, id) in orderedIDs.enumerated() where visitedWCIDSet.contains(id) {
                let cellSize = customSpaceSizes["\(layout.blockID)-\(layout.spaceNumber)"]
                    ?? customSpaceSize
                    ?? CGSize(width: CGFloat(spaceSize), height: CGFloat(spaceSize))
                let rect = layout.rect(index: index, total: count, cellSize: cellSize)
                let checkmark = Path(checkmarkIn: rect)
                if favoriteWCIDSet.contains(id) {
                    newFavoritePath.addPath(checkmark)
                } else {
                    newPlainPath.addPath(checkmark)
                }
            }
        }

        let finalFavoritePath = newFavoritePath
        let finalPlainPath = newPlainPath
        withAnimation(.smooth.speed(2.0)) {
            self.favoritePath = finalFavoritePath
            self.plainPath = finalPlainPath
        }
    }
}
