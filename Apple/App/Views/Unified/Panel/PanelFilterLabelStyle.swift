import SwiftUI

struct PanelFilterLabelStyle: LabelStyle {
    @Environment(Unifier.self) private var unifier

    let count: Int

    func makeBody(configuration: Configuration) -> some View {
        ViewThatFits(in: .horizontal) {
            if unifier.showsPanelFilterTitles {
                HStack(spacing: 6) {
                    configuration.icon
                    configuration.title
                }
                .fixedSize()
                configuration.title.fixedSize()
            }
            HStack(spacing: 3) {
                configuration.icon
                if count > 0 {
                    Text(count, format: .number)
                        .font(.caption.weight(.bold))
                }
            }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(count == 0 ? Color.primary : Color.accentColor)
        .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
        .contentShape(.rect)
        .accessibilityRepresentation { configuration.title }
    }
}
