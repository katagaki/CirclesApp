import SwiftUI

struct NaviRouteHeader: View {
    let step: RouteStep
    let instruction: String
    let totalNeeded: Decimal?
    let onExpand: (() -> Void)?

    @ScaledMetric(relativeTo: .callout) private var minimumTextWidth = 104.0

    var body: some View {
        if let totalNeeded {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    directions
                        .frame(idealWidth: minimumTextWidth + 51, maxWidth: .infinity, alignment: .leading)
                    total(totalNeeded)
                        .fixedSize()
                }
                VStack(alignment: .trailing, spacing: 6) {
                    directions.frame(maxWidth: .infinity, alignment: .leading)
                    total(totalNeeded)
                }
            }
            .padding(.trailing, 4)
        } else {
            directions
        }
    }

    private var directions: some View {
        HStack(spacing: 11) {
            Image(systemName: step.symbolName)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Color.accentColor, in: .rect(cornerRadius: 12))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            Text(instruction)
                .font(.callout.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
        }
    }

    @ViewBuilder
    private func total(_ amount: Decimal) -> some View {
        let label = VStack(alignment: .trailing, spacing: 1) {
            Text("Navi.Buys.TotalNeeded")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
            Text(verbatim: "¥\(amount.formatted(.number))")
                .font(.title2.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .combine)

        if let onExpand {
            Button(action: onExpand) {
                label.frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            label
        }
    }
}
