import SwiftUI

struct MapSheetToggle: View {
    @Environment(Unifier.self) private var unifier

    var body: some View {
        Button {
            withAnimation(.smooth(duration: 0.29)) {
                if unifier.isMinimized {
                    unifier.expand()
                } else {
                    unifier.revealMap()
                }
            }
        } label: {
            Image(systemName: "chevron.down")
                .font(.body.weight(.semibold))
                .rotationEffect(.degrees(unifier.isMinimized ? 180 : 0))
                .frame(width: 44, height: 44)
                .contentShape(.circle)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .accessibilityLabel(unifier.isMinimized ? "Shared.OpenPanel" : "MapPanel.Minimize")
        .buttonStyle(.plain)
    }
}
