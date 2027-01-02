import SwiftUI

struct NaviBuysPreview: View {
    let buys: GuideBuys

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(buys.previewItems.indices, id: \.self) { index in
                let item = buys.previewItems[index]
                row(Text(item.name), cost: Decimal(item.cost))
            }
            if buys.additionalCount > 0 {
                row(Text("Navi.Buys.More.\(buys.additionalCount)"), cost: buys.additionalCost)
            }
        }
    }

    private func row(_ name: Text, cost: Decimal) -> some View {
        HStack(spacing: 9) {
            name.frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: "¥\(cost.formatted(.number))")
                .fontWeight(.medium)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .layoutPriority(1)
        }
        .font(.subheadline)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
