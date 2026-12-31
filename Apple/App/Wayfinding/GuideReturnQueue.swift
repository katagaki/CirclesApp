import Foundation

nonisolated struct GuideReturnQueue: Codable, Sendable {
    private(set) var pending: [RouteStop] = []
    private(set) var currentPass: [RouteStop] = []
    private(set) var previousRoute: PlannedRoute?
    private var previousWasReturn = false

    var isReturning: Bool { !currentPass.isEmpty }
    var pendingIDs: Set<Int> { Set(pending.map(\.id)) }
    var order: [Int: Int] {
        Dictionary(currentPass.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: min)
    }

    mutating func passed(_ step: RouteStep, stop: RouteStop, visited: Set<Int>) {
        guard step.isArrival else { return }
        removeVisited(visited)
        if !visited.contains(stop.circleID), !pending.contains(where: { $0.id == stop.id }) {
            pending.append(stop)
        }
    }

    mutating func removeVisited(_ visited: Set<Int>) {
        pending.removeAll { visited.contains($0.circleID) }
    }

    func shouldCircleBack(after stop: RouteStop) -> Bool {
        !isReturning && pending.contains { $0.id != stop.id }
    }

    mutating func begin(from route: PlannedRoute) {
        previousWasReturn = isReturning
        previousRoute = route
        currentPass = pending
    }

    mutating func planned(_ route: PlannedRoute?, targets: Set<Int>?, isNewPass: Bool) {
        if !isNewPass { previousRoute = nil }
        let scheduled = Set(route?.stops.map(\.id) ?? [])
        pending.removeAll { scheduled.contains($0.id) }
        guard isReturning, let targets else { return }
        let missing = targets.subtracting(scheduled).subtracting(pendingIDs)
        pending += currentPass.filter { missing.contains($0.id) }
    }

    mutating func back(to stop: RouteStop) {
        pending.removeAll { $0.id == stop.id }
    }

    mutating func undoReturn(visited: Set<Int>) -> PlannedRoute? {
        guard let previousRoute else { return nil }
        pending = currentPass
        removeVisited(visited)
        currentPass = previousWasReturn ? previousRoute.stops : []
        previousWasReturn = false
        self.previousRoute = nil
        return previousRoute
    }
}
