import SwiftData
import SwiftUI
import AXiS

struct CatalogView: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(CatalogCache.self) var catalogCache
    @Environment(Favorites.self) var favorites
    @Environment(Database.self) var database
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier
    @Environment(Events.self) var planner

    @State var isSearchActive: Bool = false
    @State var searchTerm: String = ""

    @AppStorage(wrappedValue: .grid, "Circles.DisplayMode") var displayMode: CircleDisplayMode
    @AppStorage(wrappedValue: .regular, "Circles.ListSize") var listDisplayMode: ListDisplayMode
    @AppStorage(wrappedValue: GridDisplayMode.medium.columns, "Circles.GridColumns") var gridColumns: Int

    @State var displayModeState: CircleDisplayMode = .grid
    @State var listDisplayModeState: ListDisplayMode = .regular
    @State var gridColumnsState: Int = GridDisplayMode.medium.columns

    @AppStorage(wrappedValue: false, "Database.Initialized") var isDatabaseInitialized: Bool
    @AppStorage(wrappedValue: true, "Customization.DoubleTapToVisit") var isDoubleTapToVisitEnabled: Bool

    @State var corporateBooths: [CorporateBooth] = []

    @Namespace var namespace

    var displayedCorporateBooths: [CorporateBooth] {
        let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return corporateBooths }
        return corporateBooths.filter {
            $0.name.localizedCaseInsensitiveContains(term) || String($0.boothNumber).hasPrefix(term)
        }
    }

    var body: some View {
        ZStack(alignment: .center) {
            let doubleTapAction = isDoubleTapToVisitEnabled ? toggleVisitState : nil
            if selections.isCorporate {
                let corporateDoubleTap: ((CorporateBooth) -> Void)? = isDoubleTapToVisitEnabled ? { booth in
                    let boothID = booth.id
                    let eventNumber = planner.activeEventNumber
                    Task.detached {
                        let actor = VisitActor(modelContainer: sharedModelContainer)
                        await actor.toggleCorporateVisit(boothID: boothID, eventNumber: eventNumber)
                    }
                } : nil
                CorporateGrid(
                    booths: displayedCorporateBooths,
                    columns: gridColumnsState,
                    onSelect: { booth in
                        unifier.append(.corporateDetail(booth: booth))
                    },
                    onDoubleTap: corporateDoubleTap
                )
            } else if catalogCache.isLoading {
                ProgressView("Circles.Loading")
                Color.clear
            } else {
                switch displayModeState {
                case .grid:
                    if let searchedCircles = catalogCache.searchedCircles {
                        CircleGrid(
                            columns: $gridColumnsState,
                            circles: searchedCircles,
                            namespace: namespace,
                            onSelect: { circle in
                                unifier.append(.namespacedCircleDetail(circle: circle, namespace: namespace))
                            },
                            onDoubleTap: doubleTapAction
                        )
                    } else {
                        CircleGrid(
                            columns: $gridColumnsState,
                            circles: catalogCache.displayedCircles,
                            showsOverlayWhenEmpty: !selections.genres.isEmpty || selections.map != nil,
                            namespace: namespace,
                            onSelect: { circle in
                                unifier.append(.namespacedCircleDetail(circle: circle, namespace: namespace))
                            },
                            onDoubleTap: doubleTapAction
                        )
                    }
                case .list:
                    if let searchedCircles = catalogCache.searchedCircles {
                        CircleList(
                            circles: searchedCircles,
                            displayMode: $listDisplayModeState,
                            namespace: namespace,
                            onSelect: { circle in
                                unifier.append(.namespacedCircleDetail(circle: circle, namespace: namespace))
                            },
                            onDoubleTap: doubleTapAction
                        )
                    } else {
                        CircleList(
                            circles: catalogCache.displayedCircles,
                            showsOverlayWhenEmpty: !selections.genres.isEmpty || selections.map != nil,
                            displayMode: $listDisplayModeState,
                            namespace: namespace,
                            onSelect: { circle in
                                unifier.append(.namespacedCircleDetail(circle: circle, namespace: namespace))
                            },
                            onDoubleTap: doubleTapAction
                        )
                    }
                }
                if selections.genres.isEmpty && selections.map == nil && catalogCache.searchedCircles == nil {
                    ContentUnavailableView(
                        "Circles.NoFilterSelected",
                        systemImage: "questionmark.square.dashed",
                        description: Text("Circles.NoFilterSelected.Description")
                    )
                }
            }
        }
        .navigationTitle(selections.isCorporate ? "ViewTitle.Corporate" : "ViewTitle.Circles")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            CatalogToolbar()
            ToolbarSpacer(.fixed, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) {
                displaySettingsMenu()
            }
            SidebarPositionToolbarItem()
        }
        .searchable(
            text: $searchTerm,
            isPresented: $isSearchActive,
            placement: unifier.displayMode == .panel && unifier.isPanelSideDocked
                ? .navigationBarDrawer(displayMode: .always)
                : .toolbar,
            prompt: selections.isCorporate ? "Corporate.Search.Prompt" : "Circles.Search.Prompt"
        )
        .onAppear {
            if catalogCache.invalidationID != selections.catalogSelectionID {
                reloadDisplayedCircles()
            }
            displayModeState = displayMode
            listDisplayModeState = listDisplayMode
            gridColumnsState = gridColumns
            consumeSearchRequest()
        }
        .onChange(of: unifier.isSearchRequested) {
            consumeSearchRequest()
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
        .onChange(of: selections.catalogSelectionID) {
            reloadDisplayedCircles()
        }
        .task(id: searchTerm) {
            try? await Task.sleep(for: .milliseconds(250))
            if Task.isCancelled { return }
            await searchCircles()
        }
        .onChange(of: isSearchActive) {
            if isSearchActive && unifier.isMinimized {
                unifier.selectedDetent = .height(360)
            }
        }
        .task(id: database.corporateLoadCount) {
            guard selections.isCorporate else { return }
            corporateBooths = database.corporateBooths()
        }
        .onChange(of: selections.isCorporate) { _, isCorporate in
            if isCorporate && corporateBooths.isEmpty {
                corporateBooths = database.corporateBooths()
            }
        }
        .onChange(of: isDatabaseInitialized) {
            if !isDatabaseInitialized {
                catalogCache.displayedCircles.removeAll()
            }
        }
    }

    @ViewBuilder
    func displaySettingsMenu() -> some View {
        DisplaySettingsMenu(
            displayMode: $displayModeState,
            listDisplayMode: $listDisplayModeState,
            gridColumns: $gridColumnsState
        )
    }

    func consumeSearchRequest() {
        guard unifier.isSearchRequested else { return }
        unifier.isSearchRequested = false
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            isSearchActive = true
        }
    }

    func reloadDisplayedCircles() {
        let animated = unifier.animatesReload
        unifier.animatesReload = true

        let loadCircles = {
            catalogCache.invalidationID = selections.catalogSelectionID
            let selectedGenreIDs = selections.genres.isEmpty ? nil :
                Array(selections.genres.map({ (genre: ComiketGenre) in genre.id }))
            let selectedMapID = selections.map?.id
            let selectedBlockIDs = selections.blocks.isEmpty ? nil :
                Array(selections.blocks.map({ (block: ComiketBlock) in block.id }))
            let selectedDayID = selections.date?.id
            Task.detached(priority: .high) {
                let circleIdentifiers = await CatalogCache.fetchCircles(
                    genreIDs: selectedGenreIDs,
                    mapID: selectedMapID,
                    blockIDs: selectedBlockIDs,
                    dayID: selectedDayID,
                    database: database
                )
                let circles: [ComiketCircle]
                if let connection = await database.newReadOnlyTextConnection() {
                    circles = Database.circles(circleIdentifiers, from: connection)
                } else {
                    circles = []
                }

                await MainActor.run {
                    catalogCache.displayedCircles = circles
                    if animated {
                        withAnimation(.smooth.speed(2.0)) {
                            catalogCache.isLoading = false
                        }
                    } else {
                        catalogCache.isLoading = false
                    }
                }
            }
        }

        if animated {
            withAnimation(.smooth.speed(2.0)) {
                catalogCache.isLoading = true
            } completion: {
                loadCircles()
            }
        } else {
            catalogCache.isLoading = true
            loadCircles()
        }
    }

    func toggleVisitState(circle: ComiketCircle) {
        let circleID = circle.id
        let eventNumber = planner.activeEventNumber
        Task.detached {
            let actor = VisitActor(modelContainer: sharedModelContainer)
            await actor.toggleVisit(circleID: circleID, eventNumber: eventNumber)
        }
    }

    func searchCircles() async {
        let circleIdentifiers = await CatalogCache.searchCircles(searchTerm, database: database)
        if Task.isCancelled { return }
        if let circleIdentifiers {
            catalogCache.searchedCircles = database.circles(circleIdentifiers)
        } else {
            catalogCache.searchedCircles = nil
        }
    }
}
