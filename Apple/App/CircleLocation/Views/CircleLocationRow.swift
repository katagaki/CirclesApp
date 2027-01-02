import SwiftUI

struct CircleLocationRow: View {
    let circle: CircleSummary
    let isSelected: Bool

    var body: some View {
        NavigationLink(value: circle) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    CircleBlockPill("Shared.\(circle.day)th.Day")
                    Text(verbatim: circle.spaceName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.tint))
                }
                Text(verbatim: circle.name)
                    .font(.headline)
                if !circle.penName.isEmpty && circle.penName != circle.name {
                    Text(verbatim: circle.penName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(2)
            .padding(.vertical, 3)
            .accessibilityElement(children: .combine)
        }
    }
}
