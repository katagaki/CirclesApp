import SwiftUI

struct PanelToolbar<Content: View>: View {
    @Environment(Unifier.self) private var unifier

    @ViewBuilder let content: Content

    private var pickerWidth: CGFloat {
        switch unifier.tabStyle {
        case .menu: 64
        case .icons: 4 * MapSheetLayout.buttonSize
        case .labels:
            if unifier.isLandscapeSheet {
                unifier.windowSize.width < 756 ? 280 : 288
            } else {
                unifier.showsPanelFilterTitles ? 352 : 320
            }
        }
    }

    var body: some View {
        let wide = unifier.usesWidePanel
        let landscape = unifier.isLandscapeSheet
        let compact = landscape && (unifier.isLandscapeExpanded || unifier.windowSize.width < 756)
        HStack(spacing: compact ? 8 : 10) {
            if wide {
                UnifiedViewPicker()
                    .controlSize(.large)
                    .frame(width: pickerWidth, height: 44)
                    .glassEffect(.regular, in: .capsule)
            }
            content
            if landscape {
                if unifier.isLandscapeExpanded {
                    LandscapeClock()
                }
                MapSheetToggle()
            }
        }
        .padding(.horizontal, landscape ? (unifier.isMinimized ? 22 : 16) : (wide ? 12 : 15))
        .padding(.top, landscape ? 22 : (wide ? 12 : 0))
        .padding(.bottom, unifier.isLandscapeBar ? 22 : 11)
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    func panelIcon() -> some View {
        labelStyle(.iconOnly)
            .font(.body.weight(.medium))
            .frame(width: 44, height: 44)
            .contentShape(.circle)
            .glassEffect(.regular.interactive(), in: .circle)
    }
}
