import Foundation

extension RouteGuidance {

    var instruction: String {
        switch step.action {
        case .begin:
            return String(localized: "Route.Begin.\(stop.spaceName)")
        case .entrance(let hall):
            guard let name = RouteHall.displayName(hall) else { return String(localized: "Route.Entrance") }
            return String(localized: "Route.Entrance.\(name)")
        case .exit(let hall):
            switch hallMove {
            case .reenter(let name):
                return String(localized: "Route.Exit.Return.\(walk).\(name)")
            case .transfer(let origin, let destination):
                return String(localized: "Route.Exit.Transfer.\(walk).\(origin).\(destination)")
            default:
                guard let name = RouteHall.displayName(hall) else { return String(localized: "Route.Exit.\(walk)") }
                return String(localized: "Route.Exit.\(walk).\(name)")
            }
        case .enter(let hall):
            if case .reenter(let name) = hallMove {
                return String(localized: "Route.Enter.Return.\(name)")
            }
            guard let name = RouteHall.displayName(hall) else { return String(localized: "Route.Enter") }
            return String(localized: "Route.Enter.\(name)")
        case .turn(let turn, let passage):
            return Self.turnInstruction(turn, walk: walk, into: passage.name)
        case .arrive(let side):
            if step.path.count == 1 { return String(localized: "Route.Arrive.Here.\(stop.spaceName)") }
            switch side {
            case .left: return String(localized: "Route.Arrive.Left.\(walk).\(stop.spaceName)")
            case .right: return String(localized: "Route.Arrive.Right.\(walk).\(stop.spaceName)")
            case .ahead: return String(localized: "Route.Arrive.Ahead.\(walk).\(stop.spaceName)")
            }
        }
    }

    var compactInstruction: String {
        switch hallMove {
        case .reenter(let hall):
            return String(localized: "Route.Compact.Reenter.\(hall)")
        case .transfer(_, let hall):
            if case .exit = step.action {
                return String(localized: "Route.Compact.Exit.\(hall)")
            }
            return String(localized: "Route.Compact.Enter.\(hall)")
        case .toward(let hall):
            return String(localized: "Route.Compact.Toward.\(hall)")
        case nil:
            return turnsBack ? String(localized: "Route.Compact.TurnBack") : instruction
        }
    }

    private var walk: String {
        let blocks = step.blocks
        let direction: String
        if turnsBack {
            direction = blocks > 0
                ? String(localized: "Route.Walk.Back.Blocks.\(blocks)")
                : String(localized: "Route.Walk.Back")
        } else {
            direction = blocks > 0
                ? String(localized: "Route.Walk.Blocks.\(blocks)")
                : String(localized: "Route.Walk.Ahead")
        }
        if case .toward(let hall) = hallMove {
            return String(localized: "Route.Walk.Toward.\(direction).\(hall)")
        }
        return direction
    }

    private static func turnInstruction(_ turn: RouteTurn, walk: String, into: String) -> String {
        switch turn {
        case .left: String(localized: "Route.Turn.Left.\(walk).\(into)")
        case .right: String(localized: "Route.Turn.Right.\(walk).\(into)")
        case .straight: String(localized: "Route.Turn.Straight.\(walk).\(into)")
        }
    }

    var symbolName: String {
        if turnsBack { return "arrow.uturn.down" }
        return switch step.action {
        case .turn(.left, _): "arrow.turn.up.left"
        case .turn(.right, _): "arrow.turn.up.right"
        case .turn(.straight, _): "arrow.up"
        case .arrive: "mappin.and.ellipse"
        case .begin: "figure.walk"
        case .entrance: "door.left.hand.open"
        case .exit: "figure.walk.departure"
        case .enter: "figure.walk.arrival"
        }
    }
}

extension RouteStep {

    /// The step that puts the visitor on the route, before they have walked any of it.
    var isStart: Bool {
        switch action {
        case .begin, .entrance: true
        case .turn, .arrive, .exit, .enter: false
        }
    }

    var isArrival: Bool {
        switch action {
        case .arrive, .begin: true
        case .turn, .entrance, .exit, .enter: false
        }
    }
}

extension RoutePassage {

    var name: String {
        switch self {
        case .corridor:
            String(localized: "Route.Passage.Corridor")
        case .corridorAlong(let block):
            String(localized: "Route.Passage.CorridorAlong.\(block)")
        case .aisleBetween(let left, let right):
            String(localized: "Route.Passage.AisleBetween.\(left).\(right)")
        case .aisleThrough(let block):
            String(localized: "Route.Passage.AisleThrough.\(block)")
        }
    }
}
