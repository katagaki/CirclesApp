import SwiftData
import SwiftUI
import RADiUS
import AXiS

struct FavoritesView: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Favorites.self) var favorites
    @Environment(\.favoritesFilters) var filters
    @Environment(Database.self) var database
    @Environment(Events.self) var planner
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    @AppStorage(wrappedValue: true, "Favorites.GroupByColor") var isGroupedByColorDefault: Bool
    @AppStorage(wrappedValue: .grid, "Favorites.DisplayMode") var displayMode: CircleDisplayMode
    @AppStorage(wrappedValue: ListDisplayMode.regular, "Favorites.ListDisplayMode") var listDisplayMode: ListDisplayMode
    @AppStorage(wrappedValue: GridDisplayMode.medium.columns, "Favorites.GridColumns") var gridColumns: Int

    @State var displayModeState: CircleDisplayMode = .grid
    @State var listDisplayModeState: ListDisplayMode = .regular
    @State var gridColumnsState: Int = GridDisplayMode.medium.columns

    @AppStorage(wrappedValue: true, "Customization.DoubleTapToVisit") var isDoubleTapToVisitEnabled: Bool

    @Namespace var namespace

    var body: some View {
        ZStack(alignment: .center) {
            if selections.isCorporate {
                CorporateFavoritesView(
                    booths: favoritedCorporateBooths,
                    columns: gridColumnsState,
                    onSelect: { booth in
                        unifier.append(.corporateDetail(booth: booth))
                    },
                    onDoubleTap: doubleTapCorporateAction
                )
            } else if let favoriteCircles = favorites.circles, !isLoadingInitialContent {
                FavoritesCircleCollection(
                    groups: favoriteCircles,
                    corporateBooths: favoritedCorporateBooths,
                    displayMode: displayModeState,
                    listDisplayMode: $listDisplayModeState,
                    gridColumns: $gridColumnsState,
                    namespace: namespace,
                    onSelect: { circle in
                        unifier.append(.namespacedCircleDetail(
                            circle: circle,
                            previousCircle: { adjacentCircle(to: $0, offset: -1) },
                            nextCircle: { adjacentCircle(to: $0, offset: 1) },
                            namespace: namespace
                        ))
                    },
                    onDoubleTap: doubleTapAction,
                    onSelectCorporate: { booth in
                        unifier.append(.corporateDetail(booth: booth))
                    },
                    onDoubleTapCorporate: doubleTapCorporateAction
                )
            } else {
                ProgressView("Favorites.Loading")
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("ViewTitle.Favorites")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            FavoritesToolbar(
                displayMode: $displayModeState,
                listDisplayMode: $listDisplayModeState,
                gridColumns: $gridColumnsState
            )
        }
        .task {
            if authenticator.isUsingWithoutAccount {
                if let favoriteItems = favorites.items {
                    await prepareCircles(using: favoriteItems)
                }
                return
            }
            await favorites.loadCorporateFavorites(eventNumber: planner.activeEventNumber)
            if favorites.items == nil {
                await favorites.loadFromCache()
            }
            if !authenticator.isOfflineModeActive {
                await favorites.refresh(authToken: authenticator.token)
            }
        }
        .onAppear {
            let dateSelectionID = "D\(selections.date?.id ?? -1)"
            if favorites.invalidationID != dateSelectionID {
                if let favoriteItems = favorites.items {
                    Task { await prepareCircles(using: favoriteItems) }
                }
                favorites.invalidationID = dateSelectionID
            }

            displayModeState = displayMode
            listDisplayModeState = listDisplayMode
            gridColumnsState = gridColumns
        }
        .onChange(of: displayModeState) {
            displayMode = displayModeState
        }
        .onChange(of: listDisplayModeState) {
            listDisplayMode = listDisplayModeState
        }
        .onChange(of: gridColumnsState) {
            gridColumns = gridColumnsState
        }
        .onChange(of: selections.date) {
            if let favoriteItems = favorites.items {
                Task { await prepareCircles(using: favoriteItems) }
            }
        }

        .onChange(of: favorites.isGroupedByColor) {
            isGroupedByColorDefault = favorites.isGroupedByColor
        }
        .onChange(of: favorites.items) {
            if let favoriteItems = favorites.items {
                Task { await prepareCircles(using: favoriteItems) }
            }
        }
        .onChange(of: customEvents.loadedRevision) {
            filters.mapIDsByBlockID = [:]
            if authenticator.isUsingWithoutAccount, let favoriteItems = favorites.items {
                Task { await prepareCircles(using: favoriteItems) }
            }
        }
    }

    var isLoadingInitialContent: Bool {
        favorites.isRefreshing && (favorites.circles?.allSatisfy({ $0.value.isEmpty }) ?? true)
    }

    func prepareCircles(using favoriteItems: [UserFavorites.Response.FavoriteItem]) async {
        let favoriteCircleIdentifiers = await Favorites.mapped(using: favoriteItems, database: database)
        let mapIDsByBlockID = await mapIDsByBlockID()
        let selectedDateID = selections.date?.id

        await Task.detached(priority: .userInitiated) {
            var grouped: [String: [ComiketCircle]] = [:]
            var hasUncolored: Bool = false

            if let connection = await database.newReadOnlyTextConnection() {
                for colorKey in favoriteCircleIdentifiers.keys.sorted() {
                    if let circleIdentifiers = favoriteCircleIdentifiers[colorKey] {
                        var circles = Database.circles(circleIdentifiers, from: connection)
                        circles.sort(by: { $0.id < $1.id })
                        if let selectedDateID {
                            circles = circles.filter({ $0.day == selectedDateID })
                        }
                        if colorKey == WebCatalogColor.uncolored.rawValue && !circles.isEmpty {
                            hasUncolored = true
                        }
                        grouped[String(colorKey)] = circles
                    }
                }
            }

            await MainActor.run {
                self.filters.mapIDsByBlockID = mapIDsByBlockID
                self.filters.hasUncoloredFavorites = hasUncolored
                withAnimation(.smooth.speed(2.0)) {
                    self.favorites.circles = grouped
                }
            }
        }.value
    }

    func mapIDsByBlockID() async -> [Int: Int] {
        let actor = DataFetcher(database: await database.newReadOnlyTextConnection())
        return await actor.mapIDsByBlockID()
    }

    func adjacentCircle(to circle: ComiketCircle, offset: Int) -> ComiketCircle? {
        if let hallSections = filters.hallSections(
            of: filters.filtered(favorites.circles ?? [:]),
            maps: database.maps(),
            isGroupedByColor: favorites.isGroupedByColor
        ) {
            for section in hallSections {
                if let index = section.entries.firstIndex(where: { $0.circle == circle }) {
                    let adjacentIndex = index + offset
                    return section.entries.indices.contains(adjacentIndex)
                        ? section.entries[adjacentIndex].circle : nil
                }
            }
            return nil
        }
        for color in WebCatalogColor.allCases {
            if let circles = favorites.circles?[String(color.rawValue)],
               let index = circles.firstIndex(of: circle) {
                return circles.indices.contains(index + offset) ? circles[index + offset] : nil
            }
        }
        return nil
    }

    var doubleTapAction: ((ComiketCircle) -> Void)? {
        if isDoubleTapToVisitEnabled {
            return { circle in
                toggleVisitState(circle: circle)
            }
        }
        return nil
    }

    var favoritedCorporateBooths: [CorporateBooth] {
        guard !favorites.corporateItems.isEmpty else { return [] }
        return database.corporateBooths().filter { favorites.corporateItems[$0.id] != nil }
    }

    var doubleTapCorporateAction: ((CorporateBooth) -> Void)? {
        if isDoubleTapToVisitEnabled {
            return { booth in
                VisitActor.toggleInBackground(boothID: booth.id, eventNumber: planner.activeEventNumber)
            }
        }
        return nil
    }

    func toggleVisitState(circle: ComiketCircle) {
        VisitActor.toggleInBackground(circleID: circle.id, eventNumber: planner.activeEventNumber)
    }
}
