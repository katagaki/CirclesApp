import SwiftData
import SwiftUI
import AXiS

struct CorporateVisitedLayer: View {

    @Environment(\.colorScheme) var colorScheme
    @Environment(Events.self) var planner
    @Environment(Favorites.self) var favorites
    @Environment(Mapper.self) var mapper
    @Environment(Navigator.self) var navigator

    @Query var visits: [CorporateVisitEntry]

    @AppStorage(wrappedValue: true, "Customization.UseDarkModeMaps") var useDarkModeMaps: Bool

    let layouts: [CorporateLayout]

    var isMapInverted: Bool {
        useDarkModeMaps && colorScheme == .dark
    }

    var routeStopIDs: Set<Int> {
        guard navigator.route?.stops.first?.isCorporate == true else { return [] }
        return Set(navigator.route?.stops.map(\.circleID) ?? [])
    }

    var visitedBoothIDs: Set<Int> {
        let currentEvent = planner.activeEventNumber
        let ids = visits.filter { $0.eventNumber == currentEvent }.map(\.boothID)
        return Set(ids).subtracting(routeStopIDs)
    }

    var paths: (favorite: Path, plain: Path) {
        let visited = visitedBoothIDs
        guard !visited.isEmpty else { return (Path(), Path()) }
        var rectsByBooth: [Int: CGRect] = [:]
        for layout in layouts where visited.contains(layout.boothID) {
            if let existing = rectsByBooth[layout.boothID] {
                rectsByBooth[layout.boothID] = existing.union(layout.rect)
            } else {
                rectsByBooth[layout.boothID] = layout.rect
            }
        }
        var favoritePath = Path()
        var plainPath = Path()
        for (boothID, rect) in rectsByBooth {
            let checkmark = Path(checkmarkIn: rect, maximumSide: 48.0)
            if favorites.corporateItems[boothID] != nil {
                favoritePath.addPath(checkmark)
            } else {
                plainPath.addPath(checkmark)
            }
        }
        return (favoritePath, plainPath)
    }

    var body: some View {
        let paths = paths
        ZStack(alignment: .topLeading) {
            paths.favorite
                .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .shadow(color: .black, radius: 2)
            paths.plain
                .stroke(isMapInverted ? .black : .white,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            paths.plain
                .stroke(isMapInverted ? .white : .black,
                        style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .frame(width: mapper.canvasSize.width, height: mapper.canvasSize.height)
        .allowsHitTesting(false)
    }
}
