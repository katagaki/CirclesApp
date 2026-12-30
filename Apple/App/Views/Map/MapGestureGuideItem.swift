import SwiftUI

struct MapGestureGuideItem: View {

    @Environment(\.controlSize) private var controlSize
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    let symbol: String
    var badge: String?
    let caption: String.LocalizationValue
    let explanation: LocalizedStringKey

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let compact = controlSize == .small || controlSize == .mini
        let lines = String(localized: caption, locale: locale).split(separator: "\n", maxSplits: 1)
        let icon: (size: CGFloat, spacing: CGFloat) = switch controlSize {
        case .mini: (19.0, 2.0)
        case .small: (24.0, 4.0)
        default: (28.0, 7.0)
        }
        let layout = isLarge
            ? AnyLayout(HStackLayout(spacing: 16.0))
            : AnyLayout(VStackLayout(spacing: icon.spacing))
        layout {
            Image(systemName: symbol)
                .font(.system(size: icon.size, weight: .medium))
                .frame(width: 32.0, height: icon.size + icon.spacing)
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
            VStack(alignment: isLarge ? .leading : .center, spacing: compact ? 0.0 : 2.0) {
                if let title = lines.first {
                    Text(title)
                        .font((compact ? Font.caption : .footnote).weight(.semibold))
                }
                if lines.count > 1 {
                    Text(lines[1])
                        .font(compact ? .caption2 : .caption)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                }
            }
            .multilineTextAlignment(isLarge ? .leading : .center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: isLarge ? .leading : .center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(explanation)
    }
}
