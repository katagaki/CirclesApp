import AXiS
import ORBiT
import SwiftUI

struct UnifiedRouteStepSection: View {

    @Environment(Navigator.self) var navigator
    @Environment(Events.self) var planner
    @Environment(SharedBuysSession.self) var sharedBuys

    @State private var buysRevision = 0

    var body: some View {
        if navigator.route != nil, let step = navigator.currentStep,
           let stop = navigator.currentStop, let instruction = navigator.currentInstruction {
            let buys = buys(at: stop)
            VStack(alignment: .leading, spacing: 12.0) {
                HStack(alignment: .top, spacing: 12.0) {
                    Image(systemName: step.symbolName)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 48.0, height: 48.0)
                        .background(Color.accentColor, in: .rect(cornerRadius: 14.0))
                        .frame(width: 56.0, alignment: .leading)
                        .contentTransition(.symbolEffect(.replace))
                    Text(instruction)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                        .frame(maxWidth: .infinity, minHeight: 48.0, alignment: .leading)
                }
                if !navigator.skippedSpaces.isEmpty {
                    Label(
                        String(localized: "Route.Skipped.\(navigator.skippedSpaces.joined(separator: "、"))"),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                NaviUpcomingCircle(
                    stop: stop, isArrival: step.isArrival,
                    totalNeeded: buys.isEmpty ? nil : buys.totalNeeded
                )
                if !buys.isEmpty {
                    NaviBuysCarousel(buys: buys) { buysRevision += 1 }
                }
            }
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
