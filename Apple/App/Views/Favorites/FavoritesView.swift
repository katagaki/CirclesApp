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

    @State var gridID = UUID()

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
                            previousCircle: { previousCircle(for: $0) },
                            nextCircle: { nextCircle(for: $0) },
                            namespace: namespace
                        ))
                    },
                    onDoubleTap: doubleTapAction,
                    onSelectCorporate: { booth in
                        unifier.append(.corporateDetail(booth: booth))
                    },
                    onDoubleTapCorporate: doubleTapCorporateAction
                )
                .id(gridID)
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
        if !filters.mapIDsByBlockID.isEmpty {
            return filters.mapIDsByBlockID
        }
        let actor = DataFetcher(database: await database.newReadOnlyTextConnection())
        return await actor.mapIDsByBlockID()
    }

    func previousCircle(for circle: ComiketCircle) -> ComiketCircle? {
        if let favoriteCircles = favorites.circles {
            let colors = WebCatalogColor.allCases.map({String($0.rawValue)})
            for colorIndex in 0..<colors.count {
                if let circles = favoriteCircles[colors[colorIndex]],
                   let index = circles.firstIndex(of: circle) {
                    if index > 0 {
                        return circles[index - 1]
                    } else {
                        return nil
                    }
                }
            }
        }
        return nil
    }

    func nextCircle(for circle: ComiketCircle) -> ComiketCircle? {
        if let favoriteCircles = favorites.circles {
            let colors = WebCatalogColor.allCases.map({String($0.rawValue)})
            for colorIndex in 0..<colors.count {
                if let circles = favoriteCircles[colors[colorIndex]],
                   let index = circles.firstIndex(of: circle) {
                    if index < circles.count - 1 {
                        return circles[index + 1]
                    } else {
                        return nil
                    }
                }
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
                let boothID = booth.id
                let eventNumber = planner.activeEventNumber
                Task.detached {
                    let actor = VisitActor(modelContainer: sharedModelContainer)
                    await actor.toggleCorporateVisit(boothID: boothID, eventNumber: eventNumber)
                }
            }
        }
        return nil
    }

    func toggleVisitState(circle: ComiketCircle) {
        let circleID = circle.id
        let eventNumber = planner.activeEventNumber
        Task.detached {
            let actor = VisitActor(modelContainer: sharedModelContainer)
            await actor.toggleVisit(circleID: circleID, eventNumber: eventNumber)
        }
    }
}
