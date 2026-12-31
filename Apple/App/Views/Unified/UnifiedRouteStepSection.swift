import AXiS
import SwiftUI

struct UnifiedRouteStepSection: View {

    @Environment(Navigator.self) var navigator
    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    var body: some View {
        if let guidance = navigator.currentGuidance {
            let stop = guidance.stop
            VStack(alignment: .leading, spacing: 12.0) {
                HStack(alignment: .top, spacing: 12.0) {
                    Image(systemName: guidance.symbolName)
                        .font(.title2.weight(.bold))
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(.white)
                        .frame(width: 48.0, height: 48.0)
                        .background(Color.accentColor, in: .rect(cornerRadius: 14.0))
                        .frame(width: 56.0, alignment: .leading)
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        if navigator.returnQueue.isReturning {
                            Text("Route.Return.Active")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                        Text(guidance.instruction)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                            .contentTransition(.opacity)
                        let pending = navigator.returnQueue.pending
                        if let first = pending.first {
                            let spaces = pending.count > 2
                                ? "\(first.spaceName) +\(pending.count - 1)"
                                : pending.map(\.spaceName).formatted(.list(type: .and))
                            Label("Route.Return.Pending.\(spaces)", systemImage: "arrow.counterclockwise")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary.opacity(0.7))
                                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        }
                    }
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
                NaviUpcomingCircle(stop: stop, hall: guidance.stopHall, isArrival: guidance.step.isArrival)
                NaviBuysCarousel(
                    circleID: stop.isCorporate
                        ? BuysDatabase.corporateEntryID(for: stop.circleID)
                        : stop.circleID
                )
            }
        }
    }
}
