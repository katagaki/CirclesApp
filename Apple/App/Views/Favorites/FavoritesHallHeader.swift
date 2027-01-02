import SwiftUI

struct FavoritesHallHeader: View {

    static let height: CGFloat = 44.0

    var section: FavoritesHallSection
    var isCollapsed: Bool
    var onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 8.0) {
                Image(systemName: "chevron.down")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isCollapsed ? -90.0 : 0.0))
                    .accessibilityHidden(true)
                Group {
                    if let name = section.name {
                        Text(verbatim: name)
                    } else {
                        Text("Shared.Building.Other")
                    }
                }
                .font(.headline)
                Spacer()
                Text(section.entries.count, format: .number)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, 20.0)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background(.bar)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(isCollapsed ? "Shared.Building.Collapsed" : "Shared.Building.Expanded")
    }
}
