import Foundation
import Testing
@testable import CiRCLES

struct RouteGuidanceTests {
    let halls = [
        RouteHall(name: "East 1", rect: CGRect(x: 0, y: 0, width: 220, height: 90)),
        RouteHall(name: "East 2", rect: CGRect(x: 180, y: 0, width: 220, height: 90))
    ]

    private func plan(
        _ columns: [Int], halls: [RouteHall], closed: Bool = false, signOffset: Int = 0
    ) throws -> PlannedRoute {
        let doors = [14, 26].map { column in
            RouteDoor(
                cell: GridPoint(row: 5, column: column),
                sign: CGRect(x: column * 10 + signOffset, y: 100, width: 10, height: 10), edge: .bottom
            )
        }
        let map = WalkableMap(
            rows: 12, columns: 40, walkable: (0..<480).map { $0 / 40 == 5 },
            clearance: Array(repeating: 1, count: 480), stepCost: Array(repeating: 1, count: 480),
            islandLabels: Array(repeating: 0, count: 480), islands: [], doors: doors
        )
        let requests = columns.enumerated().map { index, column in
            RouteStopRequest(
                webCatalogID: index, circleID: index, name: "Circle \(index)", spaceName: "A\(column)",
                spaceRect: CGRect(x: column * 10, y: 60, width: 10, height: 10),
                opensSideways: false, rank: index, colorRawValue: 0
            )
        }
        let closure = RouteClosure(point: CGPoint(x: 200, y: 55), hallBoundaryX: 200)
        return try #require(RoutePlanner.plan(
            map: map, stops: requests, origin: CGPoint(x: 35, y: 55),
            closures: closed ? [closure] : [], halls: halls
        ))
    }

    @Test func announcesTheOutdoorDestinationBeforeLeavingAndAfterResuming() throws {
        let route = try plan([35], halls: halls, closed: true)
        let restored = try JSONDecoder().decode(PlannedRoute.self, from: JSONEncoder().encode(route))
        #expect(restored.steps.count == 3)
        for index in [0, 1] {
            let guidance = try #require(restored.guidance(at: index, halls: halls))
            #expect(guidance.hallMove == .transfer(origin: "East 1", destination: "East 2"))
            #expect(guidance.instruction.contains("East 2"))
            #expect(guidance.compactInstruction.contains("East 2"))
            #expect(guidance.stopHall == "East 2")
            #expect(!guidance.turnsBack)
        }
        #expect(restored.guidance(at: 0, halls: [])?.instruction.contains("East 1") == true)
        #expect(restored.guidance(at: 2, halls: halls)?.hallMove == nil)
    }

    @Test func usesTheIndoorCellWhenASignFallsOutsideTheHall() throws {
        let inset = [RouteHall(name: "East 1", rect: CGRect(x: 140, y: 0, width: 80, height: 90)), halls[1]]
        let route = try plan([35], halls: inset, closed: true, signOffset: -10)
        let exit = try #require(route.guidance(at: 0, halls: inset))
        #expect(exit.hallMove == .transfer(origin: "East 1", destination: "East 2"))
    }

    @Test func distinguishesReentryFromAnUnnamedDoor() throws {
        let single = [RouteHall(name: "East 1", rect: CGRect(x: 0, y: 0, width: 400, height: 90))]
        let detour = try plan([35], halls: single, closed: true)
        let unnamed = try plan([35], halls: [], closed: true)
        for index in [0, 1] {
            let same = try #require(detour.guidance(at: index, halls: single))
            let unknown = try #require(unnamed.guidance(at: index, halls: []))
            #expect(same.hallMove == .reenter("East 1"))
            #expect(same.stopHall == nil)
            #expect(same.instruction.contains("East 1"))
            #expect(same.compactInstruction.contains("East 1"))
            #expect(unknown.hallMove == nil)
            #expect(!unknown.instruction.contains("Route."))
            #expect(unknown.instruction != same.instruction)
        }
    }

    @Test func namesIndoorCrossingsAndKeepsArrivalControls() throws {
        let route = try plan([19, 20, 33], halls: halls)
        #expect(route.steps.count == 3)
        let crossing = try #require(route.guidance(at: 1, halls: halls))
        #expect(crossing.hallMove == .toward("East 2"))
        #expect(crossing.instruction.contains("East 2"))
        #expect(crossing.compactInstruction.contains("East 2"))
        #expect(crossing.instruction.contains("A20"))
        #expect(crossing.step.isArrival)
        #expect(!crossing.turnsBack)
        #expect(route.guidance(at: 0, halls: halls)?.stopHall == "East 1")
        #expect(route.guidance(at: 2, halls: halls)?.hallMove == nil)
    }

    @Test func recognizesAReversalEvenAfterTwoStopsAtTheSameSpot() throws {
        let route = try plan([16, 16, 8, 28, 12], halls: halls)
        let directions = route.steps.indices.compactMap { route.guidance(at: $0, halls: halls) }
        try #require(directions.map(\.turnsBack) == [false, false, true, true, true])
        #expect(directions[1].instruction == String(localized: "Route.Arrive.Here.\(directions[1].stop.spaceName)"))
        #expect(directions[2].symbolName == "arrow.uturn.down")
        #expect(directions[2].hallMove == nil)
        #expect(directions[2].instruction.contains("A8"))
        #expect(directions[4].hallMove == .toward("East 1"))
        #expect(directions[4].instruction.contains("East 1"))
    }

    @Test func chevronsFollowTheActiveAisleAndOutsideCrossing() throws {
        let route = try plan([16, 8, 9], halls: halls)
        try #require(route.steps.count == 3)
        let back = RouteStraightener.chevrons(on: route.legs[1], for: route.steps[1].path, lineWidth: 11.2)
        try #require(back.count >= 2)
        for mark in back {
            #expect(mark[1].x < mark[0].x)
            #expect(mark[1].y == 55)
            #expect(mark.allSatisfy { abs($0.y - 55) + 11.2 * 0.21 / 2 < 11.2 / 2 })
        }
        let short = RouteStraightener.chevrons(on: route.legs[2], for: route.steps[2].path, lineWidth: 11.2)
        #expect(short.isEmpty)

        let transfer = try plan([35], halls: halls, closed: true)
        let outside = try #require(transfer.guidance(at: 1, halls: halls))
        let crossing = RouteStraightener.chevrons(on: transfer.legs[0], for: outside.step.path, lineWidth: 11.2)
        let concourse = crossing.filter { $0[1].y == 105 }
        #expect(concourse.count >= 2)
        #expect(concourse.allSatisfy { $0[1].x > $0[0].x })
        #expect(crossing.allSatisfy { $0[1].y > 55 })
    }

    @Test func chevronsLeaveSpaceAroundBadgesAndThePin() throws {
        let path = [CGPoint(x: 160, y: 55), CGPoint(x: 0, y: 55)]
        let badge = CGPoint(x: 80, y: 55)
        let marks = RouteStraightener.chevrons(on: path, for: path, lineWidth: 11.2, avoiding: [badge])
        try #require(marks.count >= 2)
        #expect(marks.contains { $0[1].x > badge.x })
        #expect(marks.contains { $0[1].x < badge.x })
        #expect(marks.joined().allSatisfy { abs($0.x - badge.x) > 20 && $0.x > 20 && $0.x < 140 })
        let crowded = [40, 80, 120].map { CGPoint(x: $0, y: 55) }
        #expect(RouteStraightener.chevrons(on: path, for: path, lineWidth: 11.2, avoiding: crowded).isEmpty)
    }

    @Test func chevronsStayOnTheDrawnLineAndStopAtTheNextTurn() throws {
        let leg = [CGPoint.zero, CGPoint(x: 120, y: 0), CGPoint(x: 120, y: 160), CGPoint(x: 0, y: 160)]
        let step = [CGPoint(x: 110, y: 30), CGPoint(x: 110, y: 160)]
        let marks = RouteStraightener.chevrons(on: leg, for: step, lineWidth: 10)
        try #require(marks.count >= 2)
        for mark in marks {
            #expect(mark[1].x == 120)
            #expect(mark[1].y > mark[0].y)
            #expect(mark.allSatisfy { $0.y > 30 && $0.y < 160 && abs($0.x - 120) < 4 })
        }
        let diagonal = [CGPoint.zero, CGPoint(x: 150, y: 150)]
        let sloped = RouteStraightener.chevrons(on: diagonal, for: diagonal, lineWidth: 10)
        #expect(sloped.count >= 2)
        #expect(sloped.joined().allSatisfy { abs($0.x - $0.y) / sqrt(2) < 4 })
        #expect(RouteStraightener.chevrons(on: leg, for: [.zero, .zero], lineWidth: 10).isEmpty)
    }

    @Test func leavesUnrelatedTurnsAndCorporateFloorsAlone() throws {
        let route = try plan([16, 35], halls: halls)
        let approach = try #require(route.steps.first)
        let point = try #require(approach.path.last)
        let next = RouteStep(
            id: 1, stopIndex: 1, blocks: 1, action: .turn(.left, into: .corridor),
            path: [point, CGPoint(x: point.x, y: point.y + 30)]
        )
        let corporate = PlannedRoute(
            stops: route.stops.map { stop in
                var booth = stop
                booth.isCorporate = true
                return booth
            },
            legs: route.legs, steps: [approach, next] + route.steps.dropFirst(),
            origin: route.origin, closures: [], outsidePaths: [], skippedSpaces: []
        )
        let turn = try #require(corporate.guidance(at: 1, halls: halls))
        #expect(!turn.turnsBack)
        #expect(turn.symbolName == "arrow.turn.up.left")
        let crossing = try #require(corporate.guidance(at: 2, halls: halls))
        #expect(crossing.hallMove == nil)
        #expect(crossing.stopHall == nil)
        #expect(corporate.guidance(at: -1, halls: halls) == nil)
        #expect(corporate.guidance(at: 3, halls: halls) == nil)
    }
}
