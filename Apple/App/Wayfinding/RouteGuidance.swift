import Foundation

nonisolated struct RouteGuidance {
    enum HallMove: Equatable {
        case toward(String)
        case reenter(String)
        case transfer(origin: String, destination: String)
    }

    let step: RouteStep
    let stop: RouteStop
    let turnsBack: Bool
    let hallMove: HallMove?
    let stopHall: String?
}

extension PlannedRoute {
    func guidance(at index: Int, halls: [RouteHall]) -> RouteGuidance? {
        guard steps.indices.contains(index) else { return nil }
        let step = steps[index]
        guard stops.indices.contains(step.stopIndex) else { return nil }
        let stop = stops[step.stopIndex]
        let areas = stop.isCorporate ? [] : halls
        return RouteGuidance(
            step: step, stop: stop, turnsBack: turnsBack(at: index),
            hallMove: hallMove(at: index, halls: areas),
            stopHall: areas.count > 1 ? areas.hallName(at: stop.spaceCenter) : nil
        )
    }

    private func turnsBack(at index: Int) -> Bool {
        let step = steps[index]
        guard !step.isStart, let start = step.path.first, let end = step.path.last, start != end else { return false }
        for previous in steps[..<index].reversed() {
            guard case .arrive = previous.action, previous.stopIndex != step.stopIndex,
                  previous.path.last == start, let approach = previous.path.first else { return false }
            if approach == start { continue }
            let incoming = CGPoint(x: start.x - approach.x, y: start.y - approach.y)
            let outgoing = CGPoint(x: end.x - start.x, y: end.y - start.y)
            let dot = incoming.x * outgoing.x + incoming.y * outgoing.y
            let cross = incoming.x * outgoing.y - incoming.y * outgoing.x
            // Allow small sidesteps within 45° of reversing course.
            return dot < -abs(cross)
        }
        return false
    }

    private func hallMove(at index: Int, halls: [RouteHall]) -> RouteGuidance.HallMove? {
        let step = steps[index]
        let exitIndex: Int
        switch step.action {
        case .exit:
            exitIndex = index
        case .enter:
            exitIndex = index - 1
        case .turn, .arrive:
            guard halls.count > 1, let start = step.path.first, let end = step.path.last,
                  let origin = halls.hallName(at: start), let destination = halls.hallName(at: end),
                  origin != destination else { return nil }
            return .toward(destination)
        case .begin, .entrance:
            return nil
        }
        guard steps.indices.contains(exitIndex), steps.indices.contains(exitIndex + 1),
              steps[exitIndex].stopIndex == steps[exitIndex + 1].stopIndex,
              case .exit(let exit) = steps[exitIndex].action,
              case .enter(let entry) = steps[exitIndex + 1].action,
              let origin = RouteHall.displayName(exit),
              let destination = RouteHall.displayName(entry) else { return nil }
        return origin == destination ? .reenter(destination) : .transfer(origin: origin, destination: destination)
    }
}

extension Array where Element == RouteHall {
    func hallName(at point: CGPoint, isDoor: Bool = false) -> String? {
        var matches = filter { $0.rect.contains(point) }
        if matches.isEmpty && isDoor {
            matches = filter { $0.rect.minX <= point.x && point.x < $0.rect.maxX }
        }
        guard let left = matches.first, let right = matches.last else { return nil }
        let boundary = (left.rect.maxX + right.rect.minX) / 2
        return RouteHall.displayName((point.x < boundary ? left : right).name)
    }
}

extension RouteHall {
    static func displayName(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}
