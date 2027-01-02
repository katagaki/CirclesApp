import SwiftUI

struct MapGestureGuideItem: View {

    @Environment(\.controlSize) private var controlSize
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let symbol: String
    var badge: String?
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let explanation: LocalizedStringKey

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let compact = controlSize == .small || controlSize == .mini
        let horizontal = isLarge || controlSize == .mini
        let layout = horizontal
            ? AnyLayout(HStackLayout(spacing: isLarge ? 16.0 : 6.0))
            : AnyLayout(VStackLayout(spacing: compact ? 3.0 : 8.0))
        layout {
            Image(systemName: symbol)
                .font(.system(size: compact ? 19.0 : 28.0, weight: .medium))
                .frame(width: compact ? 22.0 : 32.0, height: compact ? 26.0 : 36.0)
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Image(systemName: badge)
                            .font(.system(size: compact ? 11.0 : 15.0, weight: .semibold))
                            .offset(x: compact ? 7.0 : 10.0, y: -3.0)
                    }
                }
                .offset(x: badge == nil ? 0.0 : -4.0)
                .frame(width: compact ? 26.0 : 44.0)
                .foregroundStyle(.tint)
            VStack(alignment: horizontal ? .leading : .center, spacing: 2.0) {
                Text(title)
                    .font((compact ? Font.caption : .footnote).weight(.semibold))
                Text(subtitle)
                    .font(compact ? .caption2 : .caption)
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
            }
            .multilineTextAlignment(horizontal ? .leading : .center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: isLarge ? .leading : .center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(explanation)
    }
}
