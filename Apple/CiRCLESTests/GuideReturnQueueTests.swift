import Foundation
import Testing
@testable import CiRCLES

struct GuideReturnQueueTests {
    private func plan(_ ids: [Int], from column: Int, ranks: [Int: Int] = [:]) throws -> PlannedRoute {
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
            map: map, stops: requests, origin: CGPoint(x: column * 10 + 5, y: 55)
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

    @Test func returnsInSkipOrderFromTheLastArrivalAndCanStepBackAcrossIt() throws {
        let route = try plan([5, 15, 25], from: 1)
        var queue = GuideReturnQueue()
        for (stop, step) in zip(route.stops, route.steps) {
            queue.passed(step, stop: stop, visited: [])
        }
        #expect(queue.shouldCircleBack(after: route.stops[2]))
        queue.begin(from: route)
        let second = try plan([25, 15, 5], from: 25, ranks: queue.order)
        queue.planned(second, targets: queue.pendingIDs, isNewPass: true)
        #expect(second.stops.map(\.id) == [5, 15, 25])
        #expect(second.origin == route.steps.last?.path.last)
        #expect(second.guidance(at: 0, halls: [], approach: queue.previousRoute?.steps.last)?.turnsBack == true)
        #expect(queue.isReturning && queue.pending.isEmpty)
        #expect(queue.undoReturn(visited: [105]) == route)
        queue.back(to: route.stops[2])
        #expect(queue.pendingIDs == [15])
        #expect(!queue.isReturning)
    }

    @Test func lastStopAndRepeatedSkipsWaitForAnExplicitReturn() throws {
        let route = try plan([5, 15], from: 1)
        var queue = GuideReturnQueue()
        queue.passed(route.steps[1], stop: route.stops[1], visited: [])
        #expect(!queue.shouldCircleBack(after: route.stops[1]))
        #expect(queue.pendingIDs == [15])
        queue.begin(from: route)
        let second = try plan([15], from: 15)
        queue.planned(second, targets: [15], isNewPass: true)
        queue.passed(second.steps[0], stop: second.stops[0], visited: [])
        #expect(queue.pendingIDs == [15])
        #expect(!queue.shouldCircleBack(after: route.stops[0]))
        queue.begin(from: second)
        queue.planned(second, targets: [15], isNewPass: true)
        #expect(queue.undoReturn(visited: []) == second)
        #expect(queue.isReturning && queue.pendingIDs == [15])
        #expect(!queue.shouldCircleBack(after: route.stops[0]))
    }

    @Test func detoursKeepDeferredStopsAndRescheduleAnUnreachableReturn() throws {
        let route = try plan([5, 15, 25], from: 1)
        var queue = GuideReturnQueue()
        queue.passed(route.steps[0], stop: route.stops[0], visited: [])
        queue.planned(try plan([15, 25], from: 5), targets: [15, 25], isNewPass: false)
        #expect(queue.pendingIDs == [5])
        queue.passed(route.steps[1], stop: route.stops[1], visited: [])
        queue.begin(from: route)
        queue.planned(try plan([5, 15], from: 25), targets: [5, 15], isNewPass: true)
        queue.planned(try plan([15], from: 25), targets: [5, 15], isNewPass: false)
        #expect(queue.pendingIDs == [5])
        #expect(queue.previousRoute == nil)
        queue.planned(nil, targets: [15], isNewPass: false)
        #expect(queue.pendingIDs == [5, 15])
        queue.planned(try plan([15], from: 25), targets: [15], isNewPass: false)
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
        queue.planned(try plan([5], from: 15), targets: [5], isNewPass: true)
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
        #expect(!guide.canCircleBack && !guide.canGoBack)
        guide.canGoBack = true
        let firstReturn = try JSONDecoder().decode(OnHandGuide.self, from: JSONEncoder().encode(guide))
        #expect(firstReturn.canGoBack)
        guide.isFinished = true
        guide.canCircleBack = true
        let pending = try JSONDecoder().decode(OnHandGuide.self, from: JSONEncoder().encode(guide))
        #expect(pending.canCircleBack)
    }
}
