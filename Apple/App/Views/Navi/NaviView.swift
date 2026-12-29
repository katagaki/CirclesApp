import AXiS
import ORBiT
import RADiUS
import SwiftData
import SwiftUI

struct NaviView: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Database.self) var database
    @Environment(Events.self) var planner
    @Environment(Favorites.self) var favorites
    @Environment(Mapper.self) var mapper
    @Environment(Navigator.self) var navigator
    @Environment(SharedBuysSession.self) var sharedBuys
    @Environment(Unifier.self) var unifier
    @Environment(UserSelections.self) var selections

    @Namespace var namespace

    @Query var visits: [CirclesVisitEntry]
    @Query var corporateVisits: [CorporateVisitEntry]

    @State var searchTerm: String = ""
    @State var isSearchActive: Bool = false
    @State var results: [ComiketCircle]?
    @State var corporateResults: [CorporateBooth]?
    @State var pendingDestination: ComiketCircle?
    @State var pendingBooth: CorporateBooth?
    @State var isOnboardingPresented: Bool = false
    @State var pendingGo: (() -> Void)?
    @State var isSafetyAlertPresented: Bool = false
    @State var pendingCustomRouteStart: (() -> Void)?
    @State var isCustomMapAlertPresented: Bool = false

    @AppStorage(wrappedValue: false, "Route.HasSeenOnboarding") var hasSeenOnboarding: Bool
    @AppStorage(wrappedValue: false, "Route.HidesSafetyAlert") var hidesSafetyAlert: Bool
    @AppStorage(wrappedValue: .grid, "Circles.DisplayMode") var displayMode: CircleDisplayMode
    @AppStorage(wrappedValue: .regular, "Circles.ListSize") var listDisplayMode: ListDisplayMode
    @AppStorage(wrappedValue: GridDisplayMode.medium.columns, "Circles.GridColumns") var gridColumns: Int

    var isMapReady: Bool {
        selections.isCorporate
            ? database.hasCorporateData
            : (selections.map != nil && selections.date != nil)
    }

    var body: some View {
        Group {
            if let corporateResults, selections.isCorporate {
                if corporateResults.isEmpty {
                    ContentUnavailableView.search(text: searchTerm)
                } else {
                    CorporateGrid(
                        booths: corporateResults,
                        columns: gridColumns,
                        showsOverlayWhenEmpty: false,
                        onSelect: startDirections(to:)
                    )
                }
            } else if let results {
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
            } else if navigator.isActive {
                NaviActiveRoute()
            } else {
                List {
                    NaviModesSection(
                        isEnabled: isMapReady,
                        ownBuysCount: ownBuysOnMap.count,
                        sharedBuysCount: sharedBuys.isActive ? sharedBuysOnMap.count : nil,
                        onChoose: { mode in go { choose(mode) } },
                        onOwnBuys: { go { routeThrough(ownBuysOnMap) } },
                        onSharedBuys: { go { routeThrough(sharedBuysOnMap) } }
                    )
                }
                .listSectionSpacing(.compact)
            }
        }
        .navigationTitle("ViewTitle.Navi")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(NaviSearchModifier(text: $searchTerm, isPresented: $isSearchActive))
        .toolbar {
            if navigator.isActive {
                ToolbarItem(placement: .bottomBar) {
                    NaviEndButton()
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
                NaviStepToolbar()
            } else {
                DefaultToolbarItem(kind: .search, placement: .bottomBar)
                ToolbarSpacer(.fixed, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("Route.Onboarding.Open", systemImage: "questionmark") {
                        navigator.pendingMode = nil
                        isOnboardingPresented = true
                    }
                }
            }
            SidebarPositionToolbarItem()
        }
        .onChange(of: navigator.isActive) {
            guard navigator.isActive else { return }
            searchTerm = ""
            isSearchActive = false
            results = nil
            corporateResults = nil
        }
        .task(id: searchTerm) {
            try? await Task.sleep(for: .milliseconds(250))
            if Task.isCancelled { return }
            await search()
        }
        .onChange(of: mapper.layouts) {
            guard let destination = pendingDestination,
                  let webCatalogID = destination.extendedInformation?.webCatalogID,
                  mapper.layouts.values.contains(where: { $0.contains(webCatalogID) }) else { return }
            pendingDestination = nil
            routeDirectly(to: webCatalogID)
        }
        .onChange(of: navigator.requestedDestination, initial: true) {
            guard let destination = navigator.requestedDestination else { return }
            navigator.requestedDestination = nil
            go { startDirections(to: destination) }
        }
        .onChange(of: navigator.openMapID) {
            guard let booth = pendingBooth else { return }
            pendingBooth = nil
            guard selections.isCorporate else { return }
            startDirections(to: booth)
        }
        .alert(
            "Route.SafetyAlert.Title",
            isPresented: $isSafetyAlertPresented
        ) {
            Button("Route.SafetyAlert.GotIt", role: .cancel) {
                continueGo()
            }
            Button("Route.SafetyAlert.DontShowAgain") {
                hidesSafetyAlert = true
                continueGo()
            }
        }
        .alert(
            "Route.CustomMapAlert.Title",
            isPresented: $isCustomMapAlertPresented
        ) {
            Button("Shared.Cancel", role: .cancel) {
                pendingCustomRouteStart = nil
            }
            Button("Route.CustomMapAlert.Continue") {
                let action = pendingCustomRouteStart
                pendingCustomRouteStart = nil
                action?()
            }
        } message: {
            Text("Route.CustomMapAlert.Message")
        }
        .alert(
            "Route.NoStops.Title",
            isPresented: Bindable(navigator).isNoStopsAlertPresented
        ) {
            Button("Shared.OK", role: .cancel) {}
        } message: {
            Text("Route.NoStops.Message")
        }
        .sheet(isPresented: $isOnboardingPresented) {
            guard hasSeenOnboarding, let mode = navigator.pendingMode else {
                navigator.pendingMode = nil
                return
            }
            proceed(with: mode)
        } content: {
            RouteOnboardingView()
        }
        .onChange(of: navigator.priorityDismissals) {
            guard let priority = navigator.chosenPriority else { return }
            navigator.chosenPriority = nil
            startRoute(favoriteColors: favoriteColors(), colorPriority: priority, includesVisited: false)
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

    var corporateBoothIDsOnMap: Set<Int> {
        guard let area = database.corporateMaps().first?.area else { return [] }
        return Set(database.corporateLayouts(inArea: area).map(\.boothID))
    }

    /// Circles or booths on the open map with something of yours still to buy.
    var ownBuysOnMap: [Int] {
        let entries = BuysDatabase.shared.entries(for: planner.activeEventNumber)
            .filter { entry in
                entry.items.contains { $0.status == .pending && !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
            }
        if selections.isCorporate {
            let onMap = corporateBoothIDsOnMap
            return entries.compactMap(\.corporateBoothID).filter { onMap.contains($0) }
        }
        let circleIDs = entries.filter { !$0.isCorporate }.map(\.circleID)
        return webCatalogIDsOnMap(for: circleIDs)
    }

    /// Circles or booths on the open map with a shared item still to buy that is yours or nobody's.
    var sharedBuysOnMap: [Int] {
        let pendingItems = sharedBuys.items
            .filter { $0.status == .pending && ($0.assignee == nil || $0.assignee == sharedBuys.actorPID) }
        if selections.isCorporate {
            let onMap = corporateBoothIDsOnMap
            let boothIDs = pendingItems.compactMap { BuysDatabase.corporateBoothID(from: $0.circleID) }
            return Array(Set(boothIDs)).filter { onMap.contains($0) }
        }
        let circleIDs = pendingItems.filter { $0.circleID > 0 }.map(\.circleID)
        return webCatalogIDsOnMap(for: Array(Set(circleIDs)))
    }

    func webCatalogIDsOnMap(for circleIDs: [Int]) -> [Int] {
        guard !circleIDs.isEmpty else { return [] }
        let onMap = Set(mapper.layouts.values.flatMap { $0 })
        return database.circles(circleIDs)
            .compactMap { $0.extendedInformation?.webCatalogID }
            .filter { onMap.contains($0) }
    }

    func routeThrough(_ webCatalogIDs: [Int]) {
        guard !webCatalogIDs.isEmpty else { return }
        let colors = favoriteColors()
        let stops = Dictionary(
            webCatalogIDs.map { ($0, colors[$0] ?? .uncolored) },
            uniquingKeysWith: { first, _ in first }
        )
        startRoute(
            favoriteColors: stops,
            colorPriority: nil,
            includesVisited: true
        )
    }

    func go(_ action: @escaping () -> Void) {
        if hidesSafetyAlert {
            action()
        } else {
            pendingGo = action
            isSafetyAlertPresented = true
        }
    }

    func continueGo() {
        let action = pendingGo
        pendingGo = nil
        action?()
    }

    func choose(_ mode: Navigator.Mode) {
        navigator.pendingMode = mode
        if hasSeenOnboarding {
            proceed(with: mode)
        } else {
            isOnboardingPresented = true
        }
    }

    func proceed(with mode: Navigator.Mode) {
        navigator.pendingMode = nil
        switch mode {
        case .efficient:
            startRoute(favoriteColors: favoriteColors(), colorPriority: nil, includesVisited: false)
        case .prioritized:
            navigator.priorityCounts = colorCounts()
            unifier.openRouteScreen(.routePriority)
        }
    }

    func startDirections(to destination: RouteDestination) {
        pendingDestination = nil
        pendingBooth = nil
        switch destination {
        case .circle(let circle):
            startDirections(to: circle)
        case .booth(let booth):
            if selections.isCorporate {
                startDirections(to: booth)
            } else {
                pendingBooth = booth
                selections.isCorporate = true
            }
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
        if !selections.isCorporate, mapper.layouts.values.contains(where: { $0.contains(webCatalogID) }) {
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

    /// The circle is on another hall or day: opens that map first, and the route starts once
    /// its layouts have loaded.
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

    /// How many favourites of each colour sit on the open map, so the colour list only
    /// offers colours the route could actually visit.
    func colorCounts() -> [WebCatalogColor: Int] {
        let colors = favoriteColors()
        var counts: [WebCatalogColor: Int] = [:]
        if selections.isCorporate {
            for boothID in corporateBoothIDsOnMap {
                if let color = colors[boothID] {
                    counts[color, default: 0] += 1
                }
            }
            return counts
        }
        for webCatalogIDs in mapper.layouts.values {
            for webCatalogID in webCatalogIDs {
                if let color = colors[webCatalogID] {
                    counts[color, default: 0] += 1
                }
            }
        }
        return counts
    }

    func favoriteColors() -> [Int: WebCatalogColor] {
        if selections.isCorporate {
            return favorites.corporateItems.mapValues(\.color)
        }
        return (favorites.wcIDMappedItems ?? [:]).mapValues(\.favorite.color)
    }

    func startRoute(favoriteColors: [Int: WebCatalogColor], colorPriority: [WebCatalogColor]?, includesVisited: Bool) {
        let eventNumber = planner.activeEventNumber
        if selections.isCorporate {
            guard let area = database.corporateMaps().first?.area else { return }
            let layouts = database.corporateLayouts(inArea: area)
            let booths = database.corporateBooths()
            navigator.start(
                Navigator.Context(
                    eventNumber: eventNumber,
                    mapID: 0,
                    mapName: String(localized: "Shared.Building.Corporate"),
                    hall: nil,
                    day: 0,
                    layouts: [:],
                    favoriteColors: favoriteColors,
                    visitedCircleIDs: includesVisited
                        ? []
                        : corporateVisits.filter { $0.eventNumber == eventNumber }.map(\.boothID),
                    colorPriority: colorPriority,
                    isCorporate: true,
                    corporateArea: area,
                    corporateBooths: booths,
                    corporateLayouts: layouts
                ),
                database: database
            )
            return
        }
        guard let map = selections.map, let date = selections.date else { return }
        let hall = ComiketHall(rawValue: map.filename)
        if !authenticator.isUsingWithoutAccount && hall == nil { return }
        let context = Navigator.Context(
            eventNumber: eventNumber,
            mapID: map.id,
            mapName: map.name,
            hall: hall,
            mapFilename: authenticator.isUsingWithoutAccount ? map.filename : nil,
            customSpaceSize: authenticator.isUsingWithoutAccount
                ? CGFloat(customEvents.spaceSize(forMapID: map.id))
                : nil,
            day: date.id,
            layouts: mapper.layouts,
            favoriteColors: favoriteColors,
            visitedCircleIDs: includesVisited
                ? []
                : visits.filter { $0.eventNumber == eventNumber }.map(\.circleID),
            colorPriority: colorPriority
        )
        if authenticator.isUsingWithoutAccount {
            pendingCustomRouteStart = {
                navigator.start(context, database: database)
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(150))
                if pendingCustomRouteStart != nil {
                    isCustomMapAlertPresented = true
                }
            }
        } else {
            navigator.start(context, database: database)
        }
    }
}
