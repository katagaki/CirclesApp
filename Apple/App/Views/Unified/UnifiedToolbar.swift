import SwiftUI

struct UnifiedToolbar: ToolbarContent {

    @Environment(Authenticator.self) var authenticator
    @Environment(Oasis.self) var oasis
    @Environment(Unifier.self) var unifier

    let namespace: Namespace.ID

    var body: some ToolbarContent {
        if !oasis.isShowing && !authenticator.isAuthenticating {
            ToolbarItem(placement: .topBarLeading) {
                UnifiedControl()
                    .fixedSize()
                    .foregroundStyle(.primary)
                    .glassEffect(.regular.interactive())
                    .adaptiveShadow()
                    .opacity(unifier.presentedControlMenu == nil && !unifier.isLandscapeExpanded ? 1.0 : 0.0)
            }
            .sharedBackgroundVisibility(.hidden)
        }
        ToolbarItem(placement: .topBarTrailing) {
            HStack(spacing: 8.0) {
                CircleToolsButton()
                MyComiketButton()
                if unifier.isLandscapeSheet {
                    LandscapeClock()
                }
            }
            .opacity(unifier.isLandscapeExpanded ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                unifier.mapActionsFrame = frame
            }
        }
        .sharedBackgroundVisibility(.hidden)
        if unifier.displayMode == .sheet || (unifier.isLandscapeSheet && !unifier.isPresenting) {
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) {
                Button("Shared.OpenPanel", systemImage: "chevron.up") {
                    unifier.show()
                }
                .opacity(unifier.isPresenting ? 0.0 : 1.0)
                .disabled(unifier.isPresenting)
                .animation(.easeInOut(duration: 0.2), value: unifier.isPresenting)
            }
            .matchedTransitionSource(id: "BottomPanel", in: namespace)
            .sharedBackgroundVisibility(unifier.isPresenting ? .hidden : .visible)
        }
    }
}
