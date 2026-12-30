import AXiS
import RADiUS
import SwiftUI

extension NaviView {
    @ViewBuilder
    func circleResults(_ results: [ComiketCircle]) -> some View {
        if results.isEmpty {
            ContentUnavailableView.search(text: searchTerm)
        } else {
            switch displayMode {
            case .grid:
                CircleGrid(
                    columns: $gridColumns,
                    circles: results,
                    namespace: namespace,
                    onSelect: startDirections(to:)
                )
            case .list:
                CircleList(
                    circles: results,
                    displayMode: $listDisplayMode,
                    namespace: namespace,
                    onSelect: startDirections(to:)
                )
            }
        }
    }

    func search() async {
        if selections.isCorporate {
            results = nil
            let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty else {
                corporateResults = nil
                return
            }
            corporateResults = database.corporateBooths().filter {
                $0.name.localizedCaseInsensitiveContains(term) || String($0.boothNumber).hasPrefix(term)
            }
            return
        }
        corporateResults = nil
        if let identifiers = await CatalogCache.searchCircles(searchTerm, database: database) {
            results = database.circles(identifiers)
        } else {
            results = nil
        }
    }

    func startDirections(to booth: CorporateBooth) {
        searchTerm = ""
        isSearchActive = false
        corporateResults = nil
        let color = favorites.corporateItems[booth.id]?.color ?? .uncolored
        startRoute(favoriteColors: [booth.id: color], colorPriority: nil, includesVisited: true)
    }

    func startDirections(to circle: ComiketCircle) {
        guard let webCatalogID = circle.extendedInformation?.webCatalogID else { return }
        searchTerm = ""
        isSearchActive = false
        if mapper.layouts.values.contains(where: { $0.contains(webCatalogID) }) {
            routeDirectly(to: webCatalogID)
        } else {
            pendingDestination = circle
            Task {
                await openMap(for: circle)
            }
        }
    }

    func routeDirectly(to webCatalogID: Int) {
        let color = favoriteColors()[webCatalogID] ?? .uncolored
        startRoute(favoriteColors: [webCatalogID: color], colorPriority: nil, includesVisited: true)
    }

    func openMap(for circle: ComiketCircle) async {
        let actor = DataFetcher(database: database.getTextDatabase())
        guard let mapID = await actor.mapID(forBlock: circle.blockID),
              let map = database.maps().first(where: { $0.id == mapID }),
              let date = database.dates().first(where: { $0.id == circle.day }) else {
            pendingDestination = nil
            return
        }
        selections.map = map
        selections.date = date
    }
}
