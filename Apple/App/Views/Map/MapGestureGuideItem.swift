import SwiftUI

struct MapGestureGuideItem: View {

    @Environment(\.controlSize) private var controlSize
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let symbol: String
    var badge: String?
    let caption: LocalizedStringKey
    let explanation: LocalizedStringKey

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let compact = controlSize == .small
        let layout = isLarge
            ? AnyLayout(HStackLayout(spacing: 16.0))
            : AnyLayout(VStackLayout(spacing: compact ? 4.0 : 7.0))
        layout {
            Image(systemName: symbol)
                .font(.system(size: compact ? 24.0 : 28.0, weight: .medium))
                .frame(width: 32.0, height: compact ? 28.0 : 34.0)
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Image(systemName: badge)
                            .font(.system(size: 15.0, weight: .semibold))
                            .offset(x: 10.0, y: -3.0)
                    }
                }
                .offset(x: badge == nil ? 0.0 : -4.0)
                .frame(width: 44.0)
                .foregroundStyle(.tint)
            Text(caption)
                .font((compact ? Font.caption : .footnote).weight(.medium))
                .multilineTextAlignment(isLarge ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: isLarge ? .leading : .center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(explanation)
    }
}
