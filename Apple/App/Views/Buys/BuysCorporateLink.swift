import SwiftUI
import AXiS

struct BuysCorporateLink: View {

    @Environment(Unifier.self) var unifier

    let booth: CorporateBooth

    var body: some View {
        Button {
            unifier.append(.corporateDetail(booth: booth))
        } label: {
            HStack(spacing: 6.0) {
                Text(booth.name)
                    .fontWeight(.semibold)
                CircleBlockPill("Shared.Building.Corporate")
                CircleBlockPill(LocalizedStringKey(String(booth.boothNumber)))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
    }
}
