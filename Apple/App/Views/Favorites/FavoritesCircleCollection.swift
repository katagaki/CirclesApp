import SwiftUI
import AXiS

struct FavoritesCircleCollection: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Favorites.self) var favorites
    @EnvironmentObject var filters: FavoritesFilters

    var groups: [String: [ComiketCircle]]
    var corporateGrid: FavoritesCorporateGrid?
    var displayMode: CircleDisplayMode
    @Binding var listDisplayMode: ListDisplayMode
    @Binding var gridColumns: Int
    var namespace: Namespace.ID
    var onSelect: (ComiketCircle) -> Void
    var onDoubleTap: ((ComiketCircle) -> Void)?

    var filteredGroups: [String: [ComiketCircle]] {
        let filteredColors = filters.colors
        let filteredHalls = filters.halls
        if filteredColors.isEmpty && filteredHalls.isEmpty {
            return groups
        }

        let mapIDsByBlockID = filters.mapIDsByBlockID
        var results: [String: [ComiketCircle]] = [:]
        for (colorKey, circles) in groups {
            if !filteredColors.isEmpty && !filteredColors.contains(Int(colorKey) ?? -1) {
                continue
            }
            if filteredHalls.isEmpty {
                results[colorKey] = circles
            } else {
                results[colorKey] = circles.filter({
                    if let mapID = mapIDsByBlockID[$0.blockID] {
                        return filteredHalls.contains(mapID)
                    }
                    return false
                })
            }
        }
        return results
    }

    var body: some View {
        let groups = filteredGroups
        let hasCircles = groups.values.contains { !$0.isEmpty }
        Group {
            if !hasCircles, let corporateGrid {
                ScrollView { corporateGrid }
            } else if favorites.isGroupedByColor {
                switch displayMode {
                case .grid:
                    ColorGroupedCircleGrid(
                        columns: $gridColumns,
                        groups: groups,
                        showsOverlayWhenEmpty: false,
                        namespace: namespace,
                        onSelect: onSelect,
                        onDoubleTap: onDoubleTap,
                        corporateGrid: corporateGrid
                    )
                case .list:
                    ColorGroupedCircleList(
                        groups: groups,
                        showsOverlayWhenEmpty: false,
                        displayMode: $listDisplayMode,
                        namespace: namespace,
                        onSelect: onSelect,
                        onDoubleTap: onDoubleTap,
                        corporateGrid: corporateGrid
                    )
                }
            } else {
                let circles = groups.values.flatMap({ $0 }).sorted(by: { $0.id < $1.id })
                switch displayMode {
                case .grid:
                    CircleGrid(
                        columns: $gridColumns,
                        circles: circles,
                        showsOverlayWhenEmpty: false,
                        namespace: namespace,
                        onSelect: onSelect,
                        onDoubleTap: onDoubleTap,
                        corporateGrid: corporateGrid
                    )
                case .list:
                    CircleList(
                        circles: circles,
                        showsOverlayWhenEmpty: false,
                        displayMode: $listDisplayMode,
                        namespace: namespace,
                        onSelect: onSelect,
                        onDoubleTap: onDoubleTap,
                        corporateGrid: corporateGrid
                    )
                }
            }
        }
        .overlay {
            if !hasCircles && corporateGrid == nil {
                if authenticator.isUsingWithoutAccount {
                    if customEvents.activeEvent?.maps.isEmpty ?? true {
                        ContentUnavailableView {
                            Label("CustomEvents.NoMaps", systemImage: "map")
                        } description: {
                            Text("CustomEvents.AddCircle.ImportMapFirst")
                        } actions: {
                            MapImportButtons()
                        }
                    } else {
                        ContentUnavailableView(
                            "Favorites.NoFavorites",
                            systemImage: "star.leadinghalf.filled",
                            description: Text("CustomEvents.Favorites.Empty.Description")
                        )
                    }
                } else {
                    ContentUnavailableView(
                        "Favorites.NoFavorites",
                        systemImage: "star.leadinghalf.filled",
                        description: Text("Favorites.NoFavorites.Description")
                    )
                }
            }
        }
    }
}
