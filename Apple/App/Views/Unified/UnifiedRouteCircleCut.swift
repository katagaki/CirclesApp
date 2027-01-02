import AXiS
import SwiftUI

/// The cut of the circle the route is heading to. Tapping it opens the circle in the panel.
struct UnifiedRouteCircleCut: View {

    @Environment(Unifier.self) var unifier

    @Namespace var namespace

    let circle: ComiketCircle?

    var body: some View {
        Group {
            if let circle {
                Button {
                    unifier.append(.circleDetail(circle: circle))
                } label: {
                    CircleCutImage(
                        circle, in: namespace, cutType: .catalog,
                        showSpaceName: .constant(false), showDay: .constant(false)
                    )
                }
                .buttonStyle(.plain)
            } else {
                Rectangle()
                    .fill(.quaternary)
            }
        }
        .frame(width: 56.0, height: 80.0)
    }
}
