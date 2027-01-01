import AXiS
import ORBiT
import SwiftUI

struct UnifiedRouteStepSection: View {

    @Environment(Navigator.self) var navigator
    @Environment(Events.self) var planner
    @Environment(SharedBuysSession.self) var sharedBuys
    @Environment(Unifier.self) private var unifier

    @State private var buysRevision = 0
    @State private var isWide = false

    private var isCompact: Bool {
        unifier.displayMode == .sheet && unifier.selectedDetent != .large
    }

    var body: some View {
        if navigator.route != nil, let step = navigator.currentStep,
           let stop = navigator.currentStop, let instruction = navigator.currentInstruction {
            let buys = buys(at: stop)
            let sideBySide = isWide && !isCompact && !buys.isEmpty
            let layout = sideBySide
                ? AnyLayout(HStackLayout(alignment: .top, spacing: 28))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            layout {
                VStack(alignment: .leading, spacing: 11) {
                    NaviRouteHeader(
                        step: step, instruction: instruction, totalNeeded: buys.isEmpty ? nil : buys.totalNeeded,
                        onExpand: isCompact ? { unifier.selectedDetent = .large } : nil
                    )
                    if !navigator.skippedSpaces.isEmpty {
                        Label(
                            String(localized: "Route.Skipped.\(navigator.skippedSpaces.joined(separator: "、"))"),
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    NaviUpcomingCircle(
                        stop: stop, isArrival: step.isArrival, isCompact: isCompact, buys: buys
                    )
                }
                .frame(width: sideBySide ? 377 : nil)
                if !isCompact && !buys.isEmpty {
                    NaviBuysCarousel(buys: buys) { buysRevision += 1 }
                }
            }
            .onGeometryChange(for: Bool.self) { $0.size.width > 740 } action: { isWide = $0 }
        }
    }

    private func buys(at stop: RouteStop) -> GuideBuys {
        _ = buysRevision
        let circleID = stop.isCorporate ? BuysDatabase.corporateEntryID(for: stop.circleID) : stop.circleID
        return GuideBuys(
            circleID: circleID,
            ownItems: BuysDatabase.shared.entry(for: circleID, eventNumber: planner.activeEventNumber)?.items ?? [],
            sharedItems: sharedBuys.isActive ? sharedBuys.items : [],
            actorPID: sharedBuys.actorPID
        )
    }
}
