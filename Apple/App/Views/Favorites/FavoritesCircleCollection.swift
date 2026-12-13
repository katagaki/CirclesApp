import SwiftUI
import AXiS

struct FavoritesCircleCollection: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Favorites.self) var favorites
    @Environment(Unifier.self) var unifier
    @EnvironmentObject var filters: FavoritesFilters

    var groups: [String: [ComiketCircle]]
    var corporateBooths: [CorporateBooth] = []
    var displayMode: CircleDisplayMode
    @Binding var listDisplayMode: ListDisplayMode
    @Binding var gridColumns: Int
    var namespace: Namespace.ID
    var onSelect: (ComiketCircle) -> Void
    var onDoubleTap: ((ComiketCircle) -> Void)?
    var onSelectCorporate: ((CorporateBooth) -> Void)?
    var onDoubleTapCorporate: ((CorporateBooth) -> Void)?

    var filteredCorporateBooths: [CorporateBooth] {
        let filteredHalls = filters.halls
        if !filteredHalls.isEmpty && !filteredHalls.contains(FavoritesFilters.corporateHallID) {
            return []
        }
        let filteredColors = filters.colors
        guard !filteredColors.isEmpty else { return corporateBooths }
        return corporateBooths.filter { booth in
            guard let color = favorites.corporateItems[booth.id]?.color else { return false }
            return filteredColors.contains(color.rawValue)
        }
    }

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
        let corporate = filteredCorporateBooths
        let hasCircles = !groups.allSatisfy({ $0.value.isEmpty })
        let hasCorporate = !corporate.isEmpty
        Group {
            if !hasCircles && hasCorporate, let onSelectCorporate {
                ScrollView {
                    FavoritesCorporateGrid(
                        booths: corporate,
                        columns: gridColumns,
                        onSelect: onSelectCorporate,
                        onDoubleTap: onDoubleTapCorporate
                    )
                }
            } else {
                VStack(spacing: 0.0) {
                    if hasCorporate, let onSelectCorporate {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0.0) {
                                HStack {
                                    CircleBlockPill("Shared.Building.Corporate", size: .large)
                                    Spacer()
                                }
                                .padding(.horizontal, 12.0)
                                .padding(.vertical, 8.0)
                                FavoritesCorporateGrid(
                                    booths: corporate,
                                    columns: gridColumns,
                                    onSelect: onSelectCorporate,
                                    onDoubleTap: onDoubleTapCorporate
                                )
                            }
                        }
                        .frame(maxHeight: 220.0)
                        Divider()
                    }
                    if favorites.isGroupedByColor {
                        switch displayMode {
                        case .grid:
                            ColorGroupedCircleGrid(
                                columns: $gridColumns,
                                groups: groups,
                                showsOverlayWhenEmpty: false,
                                namespace: namespace,
                                onSelect: onSelect,
                                onDoubleTap: onDoubleTap
                            )
                        case .list:
                            ColorGroupedCircleList(
                                groups: groups,
                                showsOverlayWhenEmpty: false,
                                displayMode: $listDisplayMode,
                                namespace: namespace,
                                onSelect: onSelect,
                                onDoubleTap: onDoubleTap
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
                                onDoubleTap: onDoubleTap
                            )
                        case .list:
                            CircleList(
                                circles: circles,
                                showsOverlayWhenEmpty: false,
                                displayMode: $listDisplayMode,
                                namespace: namespace,
                                onSelect: onSelect,
                                onDoubleTap: onDoubleTap
                            )
                        }
                    }
                }
            }
        }
        .overlay {
            if !hasCircles && !hasCorporate {
                if authenticator.isUsingWithoutAccount {
                    if customEvents.activeEvent?.maps.isEmpty ?? true {
                        ContentUnavailableView {
                            Label("CustomEvents.NoMaps", systemImage: "map")
                        } description: {
                            Text("CustomEvents.AddCircle.ImportMapFirst")
                        } actions: {
                            Button("CustomEvents.Import.File") {
                                unifier.isMapFileImporterPresenting = true
                            }
                            .buttonStyle(.borderedProminent)
                            Button("CustomEvents.Import.Photos") {
                                unifier.isMapPhotoPickerPresenting = true
                            }
                            .buttonStyle(.bordered)
                        }
                    } else {
                        ContentUnavailableView {
                            Label("Favorites.NoFavorites", systemImage: "star.leadinghalf.filled")
                        } description: {
                            Text("CustomEvents.Favorites.Empty.Description")
                        } actions: {
                            Button("CustomEvents.AddCircle.Title", systemImage: "plus") {
                                unifier.addCircleRequest = AddCircleRequest()
                            }
                            .buttonStyle(.borderedProminent)
                        }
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
