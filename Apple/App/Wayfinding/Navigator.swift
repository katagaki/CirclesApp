import AXiS
import CoreGraphics
import Observation
import RADiUS
import SwiftData
import SwiftUI

/// Plans a walk through the favourites on the open hall map and steps through it.
@MainActor
@Observable
final class Navigator {

    struct Context {
        let eventNumber: Int
        let mapID: Int
        let mapName: String
        let hall: ComiketHall?
        var mapFilename: String? = nil
        var customSpaceSize: CGFloat? = nil
        let day: Int
        let layouts: Mapper.Layouts
        let favoriteColors: [Int: WebCatalogColor]
        let visitedCircleIDs: [Int]
        let colorPriority: [WebCatalogColor]?
        var isCorporate: Bool = false
        var corporateArea: String? = nil
        var corporateBooths: [CorporateBooth] = []
        var corporateLayouts: [CorporateLayout] = []
        var nearestFirst = false
    }

    enum Mode {
        case efficient
        case prioritized
    }

    static let planningSpaceSize: CGFloat = 40.0

    var activePlanningSpaceSize: CGFloat {
        context?.customSpaceSize ?? Self.planningSpaceSize
    }

    private(set) var route: PlannedRoute?
    private(set) var stepIndex: Int = 0
    private(set) var isPlanning: Bool = false
    private(set) var origin: CGPoint?
    private(set) var closures: [RouteClosure] = []
    private(set) var skippedSpaces: [String] = []
    private(set) var returnQueue = GuideReturnQueue()
    private(set) var returnUnavailable = false
    private(set) var halls: [RouteHall] = []
    private(set) var pendingPoint: CGPoint?
    private(set) var selectedClosureID: UUID?
    var isNoStopsAlertPresented: Bool = false
    var isSkipAlertPresented = false
    private(set) var isTrapped: Bool = false
    private(set) var isFinished: Bool = false
    var pendingMode: Mode?
    var priorityCounts: [WebCatalogColor: Int] = [:]
    var chosenPriority: [WebCatalogColor]?
    var priorityDismissals: Int = 0

    @ObservationIgnored private var context: Context?
    @ObservationIgnored private var remainingStopIDs: Set<Int>?
    /// Where a visitor can walk in the open hall, kept once read off the map image so closures
    /// can be drawn, and routes planned, without reading it again.
    private(set) var walkableMap: WalkableMap?
    @ObservationIgnored private var walkableMapKey: String?
    @ObservationIgnored var activity: AnyObject?
    @ObservationIgnored private var hallLoadTask: Task<Void, Never>?
    @ObservationIgnored private var planningTask: Task<Void, Never>?
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var sessionLoad: Task<GuideSession?, Never>? = Task.detached(priority: .utility) {
        GuideSession.load()
    }

    var isActive: Bool { route != nil || isPlanning || isTrapped }

    var activeEventNumber: Int? { context?.eventNumber }
    var activeMapName: String? { context?.mapName }
    var activeDay: Int? { context?.day }
    var activeHall: ComiketHall? { context?.hall }
    var activeMapFilename: String? { context?.mapFilename ?? context?.hall?.rawValue }
    var activeIsCorporate: Bool { context?.isCorporate ?? false }
    var activeCorporateArea: String? { context?.corporateArea }
    var activeCorporateLayouts: [CorporateLayout] { context?.corporateLayouts ?? [] }
    var activeMapSize: CGSize? {
        guard let map = walkableMap else { return nil }
        return CGSize(
            width: CGFloat(map.columns * WalkableMap.cellSize),
            height: CGFloat(map.rows * WalkableMap.cellSize)
        )
    }

    var currentStep: RouteStep? {
        guard let route, route.steps.indices.contains(stepIndex) else { return nil }
        return route.steps[stepIndex]
    }

    var currentStop: RouteStop? {
        guard let route, let currentStep, route.stops.indices.contains(currentStep.stopIndex) else { return nil }
        return route.stops[currentStep.stopIndex]
    }

    /// Where the visitor is standing: the start of the step they are on while a route is up,
    /// so it follows them as they step through it, otherwise the spot they long-pressed.
    var currentLocation: CGPoint? {
        isFinished ? origin : currentStep?.path.first ?? origin
    }

    var currentGuidance: RouteGuidance? {
        route?.guidance(at: stepIndex, halls: halls, previousRoute: returnQueue.previousRoute)
    }

    var canCircleBack: Bool { isFinished && !returnQueue.pending.isEmpty }
    var currentStopIsVisited: Bool {
        guard let currentStop, currentStep?.isArrival == true else { return false }
        return visitedIDs().contains(currentStop.circleID)
    }
    var hasSavedStops: Bool { !returnQueue.pending.isEmpty || (returnQueue.isReturning && !isFinished) }
    var canGoBack: Bool { !isPlanning && (isFinished || stepIndex > 0 || returnQueue.previousRoute != nil) }

    var activeClosures: [RouteClosure] {
        closures.filter(\.isActive)
    }

    var canReportBlocked: Bool {
        guard !isPlanning, !isFinished, let currentStep, currentStep.path.count > 1 else { return false }
        switch currentStep.action {
        case .begin, .entrance, .enter: return false
        case .turn, .arrive, .exit: return true
        }
    }

    func start(_ context: Context, database: Database) {
        self.context = context
        sessionLoad = nil
        remainingStopIDs = nil
        returnQueue = GuideReturnQueue()
        plan(database: database)
    }

    var colorPriority: [WebCatalogColor]? {
        context?.colorPriority
    }

    private func plan(database: Database, returningFrom previous: PlannedRoute? = nil, continuing: Bool = false) {
        guard var context else { return }
        planningTask?.cancel()
        isSkipAlertPresented = false
        let history = continuing ? route : nil
        let index = stepIndex
        var nextQueue = returnQueue
        if let previous { nextQueue.begin(from: previous) }
        context.nearestFirst = continuing || nextQueue.isReturning || !nextQueue.pending.isEmpty
        let start = origin
        let targets = previous == nil ? remainingStopIDs : nextQueue.pendingIDs
        returnUnavailable = false
        isPlanning = true
        planningTask = Task {
            let route = await Self.makeRoute(
                context: context, origin: start, closures: activeClosures,
                remainingStopIDs: targets, database: database,
                cached: walkableMapKey == Self.cacheKey(context) ? walkableMap : nil,
                cachedHalls: walkableMapKey == Self.cacheKey(context) ? halls : []
            )
            guard !Task.isCancelled else { return }
            cacheMap(from: route, for: context)
            let remainder = route.route.flatMap { $0.steps.isEmpty ? nil : $0 }
            let unavailable = remainder == nil && (route.route?.skippedSpaces.isEmpty ?? true)
            if previous != nil && unavailable {
                isPlanning = false
                returnUnavailable = true
                endActivity()
                return
            }
            let trapped = remainder == nil && (!unavailable || nextQueue.isReturning || !nextQueue.pending.isEmpty)
            nextQueue.planned(remainder, targets: targets, keepHistory: (previous != nil || continuing) && !trapped)
            let planned = remainder.map { history?.continuing(after: index, with: $0) ?? $0 }
            withAnimation(.smooth) {
                self.returnQueue = nextQueue
                self.origin = continuing && planned != nil ? history?.origin : start
                self.remainingStopIDs = targets
                self.route = planned
                self.skippedSpaces = planned?.skippedSpaces ?? route.route?.skippedSpaces ?? []
                self.stepIndex = continuing && planned != nil ? index + 1 : 0
                self.isFinished = false
                self.isPlanning = false
                self.isTrapped = trapped
                self.isNoStopsAlertPresented = planned == nil && !trapped
            }
            persist()
            await updateAfterPlanning(database: database, hallName: context.mapName)
        }
    }

    private func updateAfterPlanning(database: Database, hallName: String) async {
        guard let route else {
            endActivity()
            if isTrapped { retryWhenClosuresLapse(database: database) }
            return
        }
        await storeActivityCuts(for: route.stops, database: database)
        guard !Task.isCancelled, !isFinished else { return }
        updateActivity(hallName: hallName)
    }

    private func cacheMap(from outcome: Outcome, for context: Context) {
        if let map = outcome.map {
            walkableMap = map
            walkableMapKey = Self.cacheKey(context)
        }
        if !outcome.halls.isEmpty {
            halls = outcome.halls
        }
    }

    // MARK: Long Press

    /// Holds a long-pressed spot, in the map's display coordinates, until the visitor says
    /// whether they are standing there or the way is closed there.
    func hold(_ point: CGPoint, spaceSize: CGFloat) {
        let scale = activePlanningSpaceSize / spaceSize
        withAnimation(.smooth) {
            selectedClosureID = nil
            pendingPoint = CGPoint(x: point.x * scale, y: point.y * scale)
        }
    }

    /// The aisle a closure at the long-pressed spot would seal, drawn before the visitor
    /// chooses to close it, so they can see which way it runs.
    var pendingClosureLine: (from: CGPoint, to: CGPoint)? {
        guard let pendingPoint, let walkableMap else { return nil }
        return RoutePlanner.line(through: walkableMap.closureCells(at: pendingPoint), in: walkableMap)
    }

    /// The lines across every closed way, drawn whether or not a route is up.
    var closureLines: [RouteClosureLine] {
        guard let walkableMap else { return [] }
        return RoutePlanner.seal(activeClosures, in: walkableMap).lines
    }

    func cancelHold() {
        withAnimation(.smooth) {
            pendingPoint = nil
            selectedClosureID = nil
        }
    }

    func setOriginAtHold(database: Database) {
        guard let pendingPoint else { return }
        withAnimation(.smooth) {
            origin = pendingPoint
            self.pendingPoint = nil
        }
        if isFinished {
            persist()
            return
        }
        keepRemainingStops()
        if context != nil {
            plan(database: database)
        }
    }

    /// The lines where neighbouring halls meet. Where the printed ranges overlap, the
    /// boundary is taken as the middle of the overlap.
    var hallBoundaries: [CGFloat] {
        guard context?.isCorporate != true, !(walkableMapKey?.hasPrefix("corporate-") ?? false) else {
            return []
        }
        return zip(halls, halls.dropFirst()).map { left, right in (left.rect.maxX + right.rect.minX) / 2.0 }
    }

    /// Loads the corporate floor walkable map so closures and origin pins work before a
    /// route has been planned on it.
    func loadCorporateMap(
        eventNumber: Int,
        area: String,
        layouts: [CorporateLayout],
        booths: [CorporateBooth],
        database: Database
    ) {
        Task {
            let key = Self.corporateMapKey(eventNumber: eventNumber, area: area)
            guard walkableMapKey != key else { return }
            let tables = Self.corporateTables(layouts: layouts, booths: booths)
            guard let built = await Self.buildCorporateMap(area: area, tables: tables, database: database) else {
                return
            }
            walkableMap = built.map
            walkableMapKey = key
            halls = built.halls
        }
    }

    /// Loads the halls of the open map, so their boundaries can be closed off before a
    /// route has been planned on it.
    func loadHalls(inMap mapID: Int, database: Database) {
        hallLoadTask?.cancel()
        hallLoadTask = Task {
            let fetcher = DataFetcher(database: database.newReadOnlyTextConnection())
            let halls = await fetcher.hallAreas(inMap: mapID)
            guard !Task.isCancelled else { return }
            let previousMove = currentGuidance?.hallMove
            self.halls = halls
            if activity != nil, context?.mapID == mapID, previousMove != currentGuidance?.hallMove {
                updateActivity()
            }
        }
    }

    func closeHallsAtHold(database: Database) {
        guard let pendingPoint,
              let boundary = hallBoundaries.min(by: { abs($0 - pendingPoint.x) < abs($1 - pendingPoint.x) }) else { return }
        withAnimation(.smooth) {
            closures.append(RouteClosure(point: CGPoint(x: boundary, y: pendingPoint.y), hallBoundaryX: boundary))
            self.pendingPoint = nil
        }
        replanFromCurrentStep(database: database)
    }

    func closePathAtHold(database: Database) {
        guard let pendingPoint else { return }
        withAnimation(.smooth) {
            closures.append(RouteClosure(point: pendingPoint))
            self.pendingPoint = nil
        }
        replanFromCurrentStep(database: database)
    }

    // MARK: Closures

    /// The way ahead is closed: seals off the aisle the current step turns into, or the
    /// stretch it walks if it ends at a stop, and plans again from where the step began.
    func reportBlocked(database: Database) {
        guard let route, let step = currentStep, canReportBlocked else { return }
        let next = route.steps.indices.contains(stepIndex + 1) ? route.steps[stepIndex + 1] : nil
        let stretch: [CGPoint]
        if !step.isArrival, let next, next.stopIndex == step.stopIndex, next.path.count > 1 {
            stretch = Array(next.path.prefix(12))
        } else {
            stretch = step.path
        }
        let closure: RouteClosure
        if let map = walkableMap,
           let crossing = map.narrowestCrossing(along: stretch) {
            closure = RouteClosure(point: crossing.point, across: crossing.across)
        } else {
            closure = RouteClosure(point: stretch[stretch.count / 2])
        }
        withAnimation(.smooth) {
            closures.append(closure)
        }
        replanFromCurrentStep(database: database)
    }

    @discardableResult
    func selectClosure(near point: CGPoint, spaceSize: CGFloat) -> Bool {
        let scale = activePlanningSpaceSize / spaceSize
        let target = CGPoint(x: point.x * scale, y: point.y * scale)
        guard let closure = activeClosures.first(where: {
            hypot($0.point.x - target.x, $0.point.y - target.y) < activePlanningSpaceSize
        }) else { return false }
        withAnimation(.smooth) {
            pendingPoint = nil
            selectedClosureID = closure.id
        }
        return true
    }

    func reopenSelectedClosure(database: Database) {
        guard let selectedClosureID else { return }
        withAnimation(.smooth) {
            closures.removeAll { $0.id == selectedClosureID }
            self.selectedClosureID = nil
        }
        replanFromCurrentStep(database: database)
    }

    var selectedClosureIsHallBoundary: Bool {
        closures.first { $0.id == selectedClosureID }?.hallBoundaryX != nil
    }

    func clearClosures() {
        hallLoadTask?.cancel()
        closures.removeAll()
        halls = []
        walkableMap = nil
        walkableMapKey = nil
        origin = nil
        pendingPoint = nil
        selectedClosureID = nil
    }

    /// Every way out is closed. Closures lapse on their own, so the route is planned again
    /// as soon as the first of them does.
    private func retryWhenClosuresLapse(database: Database) {
        retryTask?.cancel()
        guard let next = activeClosures.map(\.expiresAt).min() else { return }
        retryTask = Task {
            try? await Task.sleep(for: .seconds(max(1.0, next.timeIntervalSinceNow + 1.0)))
            guard !Task.isCancelled, isTrapped else { return }
            plan(database: database)
        }
    }

    private func keepRemainingStops() {
        guard let route, let step = currentStep else { return }
        remainingStopIDs = Set(route.stops[step.stopIndex...].map(\.id))
    }

    private func replanFromCurrentStep(database: Database) {
        guard context != nil else { return }
        if isFinished {
            persist()
            return
        }
        if let step = currentStep, !step.isStart, let start = step.path.first {
            origin = start
        }
        keepRemainingStops()
        plan(database: database)
    }

    func previous(database: Database) {
        guard canGoBack else { return }
        isSkipAlertPresented = false
        returnUnavailable = false
        if isFinished {
            withAnimation(.smooth) {
                isFinished = false
                origin = route?.origin
                if let currentStop { returnQueue.back(to: currentStop) }
            }
            persist()
            guard let route, let context else { return }
            Task {
                await storeActivityCuts(for: route.stops, database: database)
                if isActive && !isFinished { updateActivity(hallName: context.mapName) }
            }
            return
        }
        withAnimation(.smooth) {
            if stepIndex > 0 {
                stepIndex -= 1
            } else if let prior = returnQueue.undoReturn(visited: visitedIDs()) {
                route = prior
                origin = prior.origin
                skippedSpaces = prior.skippedSpaces
                stepIndex = max(0, prior.steps.count - 1)
                keepRemainingStops()
            }
            if let currentStop { returnQueue.back(to: currentStop) }
        }
        persist()
        updateActivity()
    }

    func next(database: Database, confirmingSkip circleID: Int? = nil, markedVisited: Bool = false) {
        guard !isPlanning, !isFinished, let route, let step = currentStep, let stop = currentStop else { return }
        if let circleID, !step.isArrival || circleID != stop.circleID { return }
        var skipping = false
        if step.isArrival {
            var visited = visitedIDs()
            if markedVisited { visited.insert(stop.circleID) }
            skipping = !visited.contains(stop.circleID)
            if skipping && circleID == nil {
                isSkipAlertPresented = true
                return
            }
            returnQueue.passed(step, stop: stop, visited: visited)
        }
        isSkipAlertPresented = false
        let departure = skipping ? currentLocation : step.path.last ?? origin
        if stepIndex + 1 < route.steps.count {
            if step.isArrival, skipping || route.steps[stepIndex + 1].path.first != departure {
                origin = departure
                remainingStopIDs = Set(route.stops.dropFirst(step.stopIndex + 1).map(\.id))
                persist()
                plan(database: database, continuing: true)
                return
            }
            withAnimation(.smooth) { stepIndex += 1 }
            persist()
            updateActivity()
        } else {
            withAnimation(.smooth) {
                origin = departure
                isFinished = true
            }
            persist()
            if returnQueue.shouldCircleBack(after: stop) {
                plan(database: database, returningFrom: route)
            } else {
                endActivity()
            }
        }
    }

    func circleBack(database: Database) {
        guard canCircleBack, !isPlanning, let route else { return }
        refreshQueuedVisits()
        if canCircleBack { plan(database: database, returningFrom: route) }
    }

    func refreshQueuedVisits() {
        guard !returnQueue.pending.isEmpty, !isPlanning else { return }
        let count = returnQueue.pending.count
        returnQueue.removeVisited(visitedIDs())
        if returnQueue.pending.count != count { persist() }
    }

    private func visitedIDs() -> Set<Int> {
        guard let context else { return [] }
        let event = context.eventNumber
        let model = sharedModelContainer.mainContext
        if context.isCorporate {
            let query = FetchDescriptor<CorporateVisitEntry>(predicate: #Predicate { $0.eventNumber == event })
            return Set((try? model.fetch(query))?.map(\.boothID) ?? [])
        }
        let query = FetchDescriptor<CirclesVisitEntry>(predicate: #Predicate { $0.eventNumber == event })
        return Set((try? model.fetch(query))?.map(\.circleID) ?? [])
    }

    func markVisitedAndContinue(database: Database) {
        guard !isPlanning, !isFinished, currentStep?.isArrival == true,
              let currentStop, let eventNumber = context?.eventNumber else { return }
        let targetID = currentStop.circleID
        let isCorporate = currentStop.isCorporate
        Task.detached {
            let actor = VisitActor(modelContainer: sharedModelContainer)
            if isCorporate {
                await actor.markCorporateVisited(boothID: targetID, eventNumber: eventNumber)
            } else {
                await actor.markVisited(circleID: targetID, eventNumber: eventNumber)
            }
        }
        next(database: database, markedVisited: true)
    }

    func end() {
        planningTask?.cancel()
        retryTask?.cancel()
        withAnimation(.smooth) {
            route = nil
            origin = nil
            pendingPoint = nil
            selectedClosureID = nil
            skippedSpaces = []
            returnQueue = GuideReturnQueue()
            isSkipAlertPresented = false
            returnUnavailable = false
            isTrapped = false
            isFinished = false
            isPlanning = false
            stepIndex = 0
        }
        context = nil
        remainingStopIDs = nil
        sessionLoad = nil
        GuideSession.remove()
        endActivity()
    }

    // MARK: Persistence

    private func persist() {
        guard let context, route != nil || isTrapped else {
            GuideSession.remove()
            return
        }
        GuideSession(
            eventNumber: context.eventNumber, mapID: context.mapID, day: context.day,
            favoriteColors: context.favoriteColors, visitedCircleIDs: context.visitedCircleIDs,
            colorPriority: context.colorPriority, route: route, stepIndex: stepIndex, origin: origin,
            closures: closures.filter(\.isActive), skippedSpaces: skippedSpaces,
            remainingStopIDs: remainingStopIDs, isTrapped: isTrapped, isFinished: isFinished,
            isCorporate: context.isCorporate, corporateArea: context.corporateArea, returnQueue: returnQueue
        ).save()
    }

    /// Picks up the session left when the app last closed, once the map it was on is open
    /// again with its layouts loaded.
    func resume(
        eventNumber: Int, mapID: Int, mapName: String, hall: ComiketHall?,
        mapFilename: String? = nil, customSpaceSize: CGFloat? = nil,
        day: Int, layouts: Mapper.Layouts, database: Database
    ) async {
        guard !layouts.isEmpty, let session = await sessionLoad?.value, !Task.isCancelled,
              sessionLoad != nil, !isActive, context == nil,
              session.isCorporate != true,
              session.eventNumber == eventNumber, session.mapID == mapID, session.day == day else { return }
        sessionLoad = nil
        context = Context(
            eventNumber: eventNumber, mapID: mapID, mapName: mapName, hall: hall,
            mapFilename: mapFilename, customSpaceSize: customSpaceSize, day: day,
            layouts: layouts, favoriteColors: session.favoriteColors,
            visitedCircleIDs: session.visitedCircleIDs, colorPriority: session.colorPriority
        )
        restore(session, mapName: mapName, database: database)
    }

    func resumeCorporate(
        eventNumber: Int, area: String, mapName: String,
        booths: [CorporateBooth], layouts: [CorporateLayout], database: Database
    ) async {
        guard !layouts.isEmpty, let session = await sessionLoad?.value, !Task.isCancelled,
              sessionLoad != nil, !isActive, context == nil,
              session.isCorporate == true,
              session.eventNumber == eventNumber,
              session.corporateArea == area else { return }
        sessionLoad = nil
        context = Context(
            eventNumber: eventNumber, mapID: 0, mapName: mapName, hall: nil, day: 0,
            layouts: [:], favoriteColors: session.favoriteColors,
            visitedCircleIDs: session.visitedCircleIDs, colorPriority: session.colorPriority,
            isCorporate: true, corporateArea: area, corporateBooths: booths, corporateLayouts: layouts
        )
        restore(session, mapName: mapName, database: database)
    }

    private func restore(_ session: GuideSession, mapName: String, database: Database) {
        remainingStopIDs = session.remainingStopIDs
        returnQueue = session.returnQueue ?? GuideReturnQueue()
        returnQueue.removeVisited(visitedIDs())
        closures = session.closures.filter(\.isActive)
        origin = session.origin
        guard let route = session.route, !session.isTrapped, !route.steps.isEmpty else {
            plan(database: database)
            return
        }
        withAnimation(.smooth) {
            self.route = route
            stepIndex = min(max(session.stepIndex, 0), route.steps.count - 1)
            skippedSpaces = session.skippedSpaces
            isFinished = session.isFinished
            if isFinished && origin == nil { origin = currentStep?.path.last }
        }
        guard !session.isFinished else { return }
        if let currentStop, returnQueue.pendingIDs.contains(currentStop.id) {
            plan(database: database, continuing: true)
            return
        }
        Task {
            await storeActivityCuts(for: route.stops, database: database)
            updateActivity(hallName: mapName)
        }
    }

    // MARK: Planning

    private struct Outcome: Sendable {
        let route: PlannedRoute?
        let map: WalkableMap?
        var halls: [RouteHall] = []
    }

    private static func cacheKey(_ context: Context) -> String {
        if context.isCorporate, let area = context.corporateArea {
            return corporateMapKey(eventNumber: context.eventNumber, area: area)
        }
        return mapKey(mapID: context.mapID, day: context.day)
    }

    private static func mapKey(mapID: Int, day: Int) -> String {
        "\(day)-\(mapID)"
    }

    private static func corporateMapKey(eventNumber: Int, area: String) -> String {
        "corporate-\(eventNumber)-\(area)"
    }

    private static func corporateTables(layouts: [CorporateLayout], booths: [CorporateBooth]) -> [RouteTable] {
        let numbers = Dictionary(booths.map { ($0.id, String($0.boothNumber)) }, uniquingKeysWith: { first, _ in first })
        return layouts.map { layout in
            RouteTable(
                rect: layout.rect,
                blockName: numbers[layout.boothID] ?? "",
                opensSideways: layout.rect.height >= layout.rect.width
            )
        }
    }

    private static func buildCorporateMap(
        area: String, tables: [RouteTable], database: Database
    ) async -> (map: WalkableMap, halls: [RouteHall])? {
        guard let image = await database.corporateMapImageAsync(forArea: area),
              let cgImage = image.cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) {
            WalkableMap.buildCorporate(image: cgImage, tables: tables)
        }.value
    }

    private static func buildMap(
        hall: ComiketHall?, mapFilename: String?, day: Int, tables: [RouteTable], database: Database
    ) async -> WalkableMap? {
        let image: UIImage?
        let entrances: HallEntrances
        if let hall {
            image = await database.mapImageAsync(for: hall, on: day, usingHighDefinition: true)
            entrances = hall.entrances
        } else if let mapFilename {
            image = await database.mapImageAsync(named: mapFilename)
            entrances = .signs
        } else {
            return nil
        }
        guard let image, let cgImage = image.cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) {
            WalkableMap.build(image: cgImage, tables: tables, entrances: entrances)
        }.value
    }

    private static func makeRoute(
        context: Context, origin: CGPoint?, closures: [RouteClosure], remainingStopIDs: Set<Int>?,
        database: Database, cached: WalkableMap?, cachedHalls: [RouteHall] = []
    ) async -> Outcome {
        if context.isCorporate {
            return await makeCorporateRoute(
                context: context, origin: origin, closures: closures,
                remainingStopIDs: remainingStopIDs, database: database,
                cached: cached, cachedHalls: cachedHalls
            )
        }
        guard context.hall != nil || context.mapFilename != nil else { return Outcome(route: nil, map: nil) }
        var stopIDs: [Int] = []
        var layoutsByStop: [Int: (LayoutCatalogMapping, Int)] = [:]
        for (layout, webCatalogIDs) in context.layouts {
            for webCatalogID in webCatalogIDs
            where context.favoriteColors[webCatalogID] != nil
                && remainingStopIDs?.contains(webCatalogID) ?? true {
                if let priority = context.colorPriority,
                   let color = context.favoriteColors[webCatalogID], !priority.contains(color) {
                    continue
                }
                stopIDs.append(webCatalogID)
                layoutsByStop[webCatalogID] = (layout, webCatalogIDs.count)
            }
        }
        guard !stopIDs.isEmpty else { return Outcome(route: nil, map: nil) }

        let fetcher = DataFetcher(database: database.newReadOnlyTextConnection())
        let tablesLayouts = await fetcher.layoutMappings(inMap: context.mapID, useHighResolutionMaps: true)
        let circles = await fetcher.routeCircles(withWebCatalogIDs: stopIDs)
        let visited = Set(await fetcher.webCatalogIDs(forCircleIDs: context.visitedCircleIDs))
        let blockNames = Dictionary(database.blocks().map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let halls = await fetcher.hallAreas(inMap: context.mapID)

        let space = context.customSpaceSize ?? planningSpaceSize
        var positions: [String: LayoutCatalogMapping] = [:]
        let tables = tablesLayouts.map { layout -> RouteTable in
            positions[layout.viewID()] = layout
            return RouteTable(
                rect: CGRect(x: CGFloat(layout.positionX), y: CGFloat(layout.positionY), width: space, height: space),
                blockName: blockNames[layout.blockID] ?? "",
                opensSideways: layout.layoutType != .aOnTop && layout.layoutType != .aOnBottom
            )
        }

        let requests = stopIDs.filter { !visited.contains($0) }.compactMap { webCatalogID -> RouteStopRequest? in
            guard let circle = circles[webCatalogID],
                  let (layout, count) = layoutsByStop[webCatalogID],
                  let position = positions[layout.viewID()] else { return nil }
            let opensSideways = layout.layoutType != .aOnTop && layout.layoutType != .aOnBottom
            let isReversed = layout.layoutType == .aOnBottom || layout.layoutType == .aOnRight
            let total = CGFloat(max(count, 1))
            let safeSuffix = max(0, min(circle.spaceNumberSuffix, count - 1))
            let index = CGFloat(min(isReversed ? count - 1 - safeSuffix : safeSuffix,
                                    count - 1))
            let base = CGRect(x: CGFloat(position.positionX), y: CGFloat(position.positionY), width: space, height: space)
            let rect = opensSideways
                ? CGRect(x: base.minX + index * space / total, y: base.minY, width: space / total, height: space)
                : CGRect(x: base.minX, y: base.minY + index * space / total, width: space, height: space / total)
            let color = context.favoriteColors[webCatalogID] ?? .uncolored
            return RouteStopRequest(
                webCatalogID: webCatalogID, circleID: circle.circleID, name: circle.name,
                spaceName: circle.spaceName, spaceRect: rect, opensSideways: opensSideways,
                rank: context.colorPriority?.firstIndex(of: color) ?? 0,
                colorRawValue: color.rawValue
            )
        }
        guard !requests.isEmpty else { return Outcome(route: nil, map: nil) }

        var map = cached
        if map == nil {
            map = await buildMap(
                hall: context.hall,
                mapFilename: context.mapFilename,
                day: context.day,
                tables: tables,
                database: database
            )
        }
        guard let map else { return Outcome(route: nil, map: nil) }
        let route = await Task.detached(priority: .userInitiated) { [nearestFirst = context.nearestFirst] in
            RoutePlanner.plan(map: map, stops: requests, origin: origin, closures: closures,
                              halls: halls, nearestFirst: nearestFirst)
        }.value
        return Outcome(route: route, map: map, halls: halls)
    }

    private static func makeCorporateRoute(
        context: Context, origin: CGPoint?, closures: [RouteClosure], remainingStopIDs: Set<Int>?,
        database: Database, cached: WalkableMap?, cachedHalls: [RouteHall]
    ) async -> Outcome {
        guard let area = context.corporateArea else { return Outcome(route: nil, map: nil) }
        let visited = Set(context.visitedCircleIDs)
        let boothsByID = Dictionary(context.corporateBooths.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var rectsByBoothID: [Int: CGRect] = [:]
        for layout in context.corporateLayouts {
            if let existing = rectsByBoothID[layout.boothID] {
                rectsByBoothID[layout.boothID] = existing.union(layout.rect)
            } else {
                rectsByBoothID[layout.boothID] = layout.rect
            }
        }

        let requests = context.favoriteColors.compactMap { boothID, color -> RouteStopRequest? in
            guard remainingStopIDs?.contains(boothID) ?? true,
                  !visited.contains(boothID),
                  let booth = boothsByID[boothID],
                  let rect = rectsByBoothID[boothID] else { return nil }
            if let priority = context.colorPriority, !priority.contains(color) {
                return nil
            }
            return RouteStopRequest(
                webCatalogID: boothID,
                circleID: boothID,
                name: booth.name,
                spaceName: String(booth.boothNumber),
                spaceRect: rect,
                opensSideways: rect.height >= rect.width,
                rank: context.colorPriority?.firstIndex(of: color) ?? 0,
                colorRawValue: color.rawValue,
                isCorporate: true
            )
        }
        guard !requests.isEmpty else { return Outcome(route: nil, map: nil) }

        let tables = corporateTables(layouts: context.corporateLayouts, booths: context.corporateBooths)
        var map = cached
        var halls: [RouteHall] = cachedHalls
        if map == nil {
            if let built = await buildCorporateMap(area: area, tables: tables, database: database) {
                map = built.map
                halls = built.halls
            }
        }
        guard let map else { return Outcome(route: nil, map: nil) }
        let floorRequests = requestsOnOneFloor(requests, halls: halls, origin: origin)
        let route = await Task.detached(priority: .userInitiated) { [nearestFirst = context.nearestFirst] in
            RoutePlanner.plan(map: map, stops: floorRequests, origin: origin, closures: closures,
                              halls: halls, nearestFirst: nearestFirst)
        }.value
        return Outcome(route: route, map: map, halls: halls)
    }

    private static func requestsOnOneFloor(
        _ requests: [RouteStopRequest], halls: [RouteHall], origin: CGPoint?
    ) -> [RouteStopRequest] {
        guard halls.count > 1 else { return requests }
        let floorIndex: (CGPoint) -> Int? = { point in halls.firstIndex { $0.rect.contains(point) } }
        let counts = Dictionary(grouping: requests) {
            floorIndex(CGPoint(x: $0.spaceRect.midX, y: $0.spaceRect.midY))
        }.mapValues(\.count)
        guard let floor = origin.flatMap(floorIndex)
                ?? counts.filter({ $0.key != nil }).max(by: { $0.value < $1.value })?.key else { return requests }
        return requests.filter { floorIndex(CGPoint(x: $0.spaceRect.midX, y: $0.spaceRect.midY)) == floor }
    }
}
