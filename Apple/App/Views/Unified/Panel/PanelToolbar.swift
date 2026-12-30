import SwiftUI

struct PanelToolbar<Content: View>: View {
    @Environment(Unifier.self) private var unifier

    @ViewBuilder let content: Content

    var body: some View {
        let wide = unifier.usesWidePanel
        HStack(spacing: 10) {
            if wide {
                UnifiedViewPicker()
                    .controlSize(.large)
                    .frame(width: unifier.showsPanelFilterTitles ? 352 : 320, height: 44)
                    .glassEffect(.regular, in: .capsule)
            }
            content
        }
        .padding(.horizontal, wide ? 12 : 15)
        .padding(.top, wide ? 12 : 0)
        .padding(.bottom, 11)
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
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
