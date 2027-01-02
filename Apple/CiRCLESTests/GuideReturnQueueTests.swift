import Foundation
import Testing
@testable import CiRCLES

struct GuideReturnQueueTests {
    private func plan(
        _ ids: [Int], from column: Int, ranks: [Int: Int] = [:], nearestFirst: Bool = false
    ) throws -> PlannedRoute {
        let map = WalkableMap(
            rows: 8, columns: 40, walkable: (0..<320).map { $0 / 40 == 5 },
            clearance: Array(repeating: 1, count: 320), stepCost: Array(repeating: 1, count: 320),
            islandLabels: Array(repeating: 0, count: 320), islands: [], doors: []
        )
        let requests = ids.map { id in
            RouteStopRequest(
                webCatalogID: id, circleID: id + 100, name: "Circle \(id)", spaceName: "A\(id)",
                spaceRect: CGRect(x: id * 10, y: 60, width: 10, height: 10),
                opensSideways: false, rank: ranks[id] ?? 0, colorRawValue: 0
            )
        }
        return try #require(RoutePlanner.plan(
            map: map, stops: requests, origin: CGPoint(x: column * 10 + 5, y: 55), nearestFirst: nearestFirst
        ))
    }

    @Test func onlyPassingAnUnvisitedArrivalQueuesIt() throws {
        let route = try plan([5, 15], from: 1)
        let stop = route.stops[0]
        var queue = GuideReturnQueue()
        let actions: [RouteAction] = [
            .entrance(hall: "A"), .turn(.left, into: .corridor), .exit(hall: "A"), .enter(hall: "B")
        ]
        for action in actions {
            let step = RouteStep(id: 0, stopIndex: 0, blocks: 0, action: action, path: [])
            queue.passed(step, stop: stop, visited: [])
        }
        queue.passed(route.steps[0], stop: stop, visited: [stop.circleID])
        #expect(queue.pending.isEmpty)
        let beginning = RouteStep(id: 0, stopIndex: 0, blocks: 0, action: .begin, path: [stop.accessPoint])
        queue.passed(beginning, stop: stop, visited: [])
        queue.passed(route.steps[0], stop: stop, visited: [])
        #expect(queue.pending == [stop])
    }

    @Test func backAndVisitChangesUndoOnlyTheirOwnSkips() throws {
        let route = try plan([5, 15, 25], from: 1)
        var queue = GuideReturnQueue()
        for index in 0...1 {
            queue.passed(route.steps[index], stop: route.stops[index], visited: [])
        }
        queue.back(to: route.stops[1])
        #expect(queue.pendingIDs == [5])
        queue.passed(route.steps[1], stop: route.stops[1], visited: [105])
        #expect(queue.pendingIDs == [15])
        queue.passed(route.steps[2], stop: route.stops[2], visited: [115, 125])
        #expect(queue.pending.isEmpty)
        #expect(!queue.shouldCircleBack(after: route.stops[2]))
    }

    @Test func returnsToTheNearestSkipFromTheLastVisitAndCanStepBackAcrossIt() throws {
        let route = try plan([5, 15, 25], from: 1)
        var queue = GuideReturnQueue()
        for (stop, step) in zip(route.stops, route.steps) {
            queue.passed(step, stop: stop, visited: [125])
        }
        #expect(queue.shouldCircleBack(after: route.stops[2]))
        queue.begin(from: route)
        let second = try plan(queue.pending.map(\.id), from: 25, nearestFirst: true)
        queue.planned(second, targets: queue.pendingIDs, keepHistory: true)
        #expect(second.stops.map(\.id) == [15, 5])
        #expect(second.origin == route.steps.last?.path.last)
        #expect(second.guidance(at: 0, halls: [], previousRoute: queue.previousRoute)?.turnsBack == true)
        #expect(queue.isReturning && queue.pending.isEmpty)
        #expect(queue.undoReturn(visited: [105]) == route)
        queue.back(to: route.stops[2])
        #expect(queue.pendingIDs == [15])
        #expect(!queue.isReturning)
    }

    @Test func skippingTheFinalStopPreservesTheLastWalkedDirection() throws {
        let first = try plan([5, 15, 35], from: 1)
        let remaining = try plan([15, 35], from: 1, nearestFirst: true)
        let route = first.continuing(after: 0, with: remaining)
        let returning = try plan([5, 35], from: 15, nearestFirst: true)
        #expect(returning.origin == route.steps.last?.path.first)
        #expect(returning.stops.first?.id == 5)
        #expect(returning.guidance(at: 0, halls: [], previousRoute: route)?.turnsBack == true)
        let ahead = try plan([35], from: 15, nearestFirst: true)
        #expect(ahead.guidance(at: 0, halls: [], previousRoute: route)?.turnsBack == false)
    }

    @Test func nearestWalkKeepsTheClosestStopEvenWhenAnotherOrderIsShorter() throws {
        let normal = try plan([5, 15, 26], from: 14)
        let nearest = try plan([5, 15, 26], from: 14, nearestFirst: true)
        #expect(normal.stops.first?.id == 5)
        #expect(nearest.stops.map(\.id) == [15, 5, 26])
        let tied = try plan([25, 15, 5], from: 15, nearestFirst: true)
        #expect(tied.stops.map(\.id) == [15, 5, 25])
        let moved = try plan([5, 15, 25], from: 24, ranks: [25: 2], nearestFirst: true)
        #expect(moved.stops.map(\.id) == [25, 15, 5])
    }

    @Test func skippingKeepsThePinAndHistoryWhenTheNextDestinationChanges() throws {
        let original = try plan([25, 15, 5], from: 6, ranks: [25: 0, 15: 1, 5: 2])
        let remaining = try plan([15, 5], from: 6, nearestFirst: true)
        let updated = original.continuing(after: 0, with: remaining)
        #expect(updated.stops.map(\.id) == [25, 5, 15])
        #expect(updated.steps[0] == original.steps[0])
        #expect(updated.steps[1].path.first == original.steps[0].path.first)
        #expect(updated.steps[1].path.first != original.steps[0].path.last)
        #expect(updated.steps.map(\.id) == [0, 1, 2])
        #expect(updated.steps.map(\.stopIndex) == [0, 1, 2])
        #expect(updated.legs.count == updated.stops.count)
        #expect(updated.guidance(at: 1, halls: [])?.stop.id == 5)
    }

    @Test func nearestWalkGoesAroundWallsAndLeavesDisconnectedStopsOut() {
        var walkable = Array(repeating: true, count: 35)
        for row in 0..<5 {
            if row < 4 { walkable[row * 7 + 2] = false }
            walkable[row * 7 + 5] = false
        }
        let map = WalkableMap(
            rows: 5, columns: 7, walkable: walkable, clearance: Array(repeating: 1, count: 35),
            stepCost: Array(repeating: 1, count: 35), islandLabels: Array(repeating: 0, count: 35),
            islands: [], doors: []
        )
        let goals = [GridPoint(row: 1, column: 3), GridPoint(row: 4, column: 1), GridPoint(row: 1, column: 6)]
        let order = Pathfinder(map: map).nearestOrder(from: GridPoint(row: 1, column: 1), through: goals)
        #expect(order == [1, 0])
    }

    @Test func lastStopAndRepeatedSkipsWaitForAnExplicitReturn() throws {
        let route = try plan([5, 15], from: 1)
        var queue = GuideReturnQueue()
        queue.passed(route.steps[1], stop: route.stops[1], visited: [])
        #expect(!queue.shouldCircleBack(after: route.stops[1]))
        #expect(queue.pendingIDs == [15])
        queue.begin(from: route)
        let second = try plan([15], from: 15)
        queue.planned(second, targets: [15], keepHistory: true)
        queue.passed(second.steps[0], stop: second.stops[0], visited: [])
        #expect(queue.pendingIDs == [15])
        #expect(!queue.shouldCircleBack(after: route.stops[0]))
        queue.begin(from: second)
        queue.planned(second, targets: [15], keepHistory: true)
        #expect(queue.undoReturn(visited: []) == second)
        #expect(queue.isReturning && queue.pendingIDs == [15])
        #expect(!queue.shouldCircleBack(after: route.stops[0]))
    }

    @Test func detoursKeepDeferredStopsAndRescheduleAnUnreachableReturn() throws {
        let route = try plan([5, 15, 25], from: 1)
        var queue = GuideReturnQueue()
        queue.passed(route.steps[0], stop: route.stops[0], visited: [])
        queue.planned(try plan([15, 25], from: 5), targets: [15, 25], keepHistory: false)
        #expect(queue.pendingIDs == [5])
        queue.passed(route.steps[1], stop: route.stops[1], visited: [])
        queue.begin(from: route)
        queue.planned(try plan([5, 15], from: 25), targets: [5, 15], keepHistory: true)
        queue.planned(try plan([15], from: 25), targets: [5, 15], keepHistory: false)
        #expect(queue.pendingIDs == [5])
        #expect(queue.previousRoute == nil)
        queue.planned(nil, targets: [15], keepHistory: false)
        #expect(queue.pendingIDs == [5, 15])
        queue.planned(try plan([15], from: 25), targets: [15], keepHistory: false)
        #expect(queue.pendingIDs == [5])
    }

    @Test func savedSessionsKeepTheQueueAndReadOlderRoutes() throws {
        let route = try plan([5, 15], from: 1)
        var session = GuideSession(
            eventNumber: 110, mapID: 1, day: 1, favoriteColors: [:], visitedCircleIDs: [],
            colorPriority: nil, route: route, stepIndex: 1, origin: route.origin,
            closures: [], skippedSpaces: [], remainingStopIDs: nil, isTrapped: false, isFinished: false
        )
        func restore(_ source: GuideSession) throws -> GuideSession {
            try JSONDecoder().decode(GuideSession.self, from: JSONEncoder().encode(source))
        }
        #expect(try restore(session).returnQueue == nil)
        var queue = GuideReturnQueue()
        queue.passed(route.steps[0], stop: route.stops[0], visited: [])
        session.returnQueue = queue
        #expect(try restore(session).returnQueue?.pending == [route.stops[0]])
        queue.begin(from: route)
        queue.planned(try plan([5], from: 15), targets: [5], keepHistory: true)
        session.returnQueue = queue
        let restored = try #require(try restore(session).returnQueue)
        #expect(restored.isReturning)
        #expect(restored.previousRoute == route)
        #expect(restored.pending.isEmpty)
    }

    @Test func watchCanReadOldProgressAndReturnFromTheFirstStep() throws {
        let legacy = """
        {
            "hallName": "East", "mapKey": "1", "instruction": "Start", "symbolName": "figure.walk",
            "stopSpace": "A05a", "stopName": "Circle", "circleID": 105, "buysEntryID": 105,
            "isCorporate": false, "colorValue": 0, "stepIndex": 0, "stepCount": 2,
            "stopNumber": 1, "stopCount": 2, "isArriving": true, "canReportBlocked": false,
            "isPlanning": false, "isTrapped": false, "isFinished": false
        }
        """
        var guide = try JSONDecoder().decode(OnHandGuide.self, from: Data(legacy.utf8))
        #expect(!guide.canCircleBack && !guide.canGoBack && !guide.isVisited)
        guide.isVisited = true
        guide.canGoBack = true
        let firstReturn = try JSONDecoder().decode(OnHandGuide.self, from: JSONEncoder().encode(guide))
        #expect(firstReturn.canGoBack && firstReturn.isVisited)
        guide.isFinished = true
        guide.canCircleBack = true
        let pending = try JSONDecoder().decode(OnHandGuide.self, from: JSONEncoder().encode(guide))
        #expect(pending.canCircleBack)
    }
}
