import SwiftUI

struct LandscapeMapImport: View {
    @Environment(Unifier.self) private var unifier

    var body: some View {
        ScrollView {
            HStack(spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("CustomEvents.NoMaps", systemImage: "map")
                        .font(.title3.bold())
                    Text("CustomEvents.NoMaps.Description")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                MapImportButtons()
            }
            .frame(maxWidth: 610)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaPadding(.top, unifier.controlFrame.maxY)
        .safeAreaPadding(.bottom, 24)
        .opacity(unifier.presentedControlMenu == .customEvent ? 0 : 1)
    }
}
