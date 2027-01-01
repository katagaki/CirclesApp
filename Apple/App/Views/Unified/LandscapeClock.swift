import SwiftUI

struct LandscapeClock: View {
    @Environment(Unifier.self) private var unifier

    var body: some View {
        let compact = unifier.windowSize.width < 756
        TimelineView(.everyMinute) { context in
            Text(context.date, style: .time)
                .font(.system(compact ? .subheadline : .body, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, compact ? 10 : 14)
                .frame(minWidth: 76, minHeight: 44)
                .glassEffect(.regular, in: .capsule)
                .accessibilityAddTraits(.updatesFrequently)
        }
        .fixedSize()
        .allowsHitTesting(false)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            if width > 0 { unifier.sheetLayout.clockWidth = width }
        }
    }
}
