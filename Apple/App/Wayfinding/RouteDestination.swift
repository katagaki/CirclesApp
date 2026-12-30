import AXiS
import CoreGraphics

enum RouteDestination: Equatable {
    case circle(ComiketCircle)
    case booth(CorporateBooth)
}

struct RouteRequest: Equatable {
    let destination: RouteDestination
    let origin: CGPoint?
}
