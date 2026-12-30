import SwiftUI

struct UnifiedPanel: View {

    @Environment(Unifier.self) var unifier

    var body: some View {
        @Bindable var unifier = unifier
        NavigationStack(path: $unifier.sheetPath) {
            ZStack {
                if !unifier.isDataReady {
                    ProgressView()
                        .opacity(unifier.isMinimized ? 0.0 : 1.0)
                } else {
                    unifier.view()
                }
            }
            .mapPanelBackground(unifier.displayMode == .panel)
            .toolbar {
                if !unifier.usesWidePanel {
                    ToolbarItem(placement: .principal) {
                        UnifiedViewPicker()
                    }
                }
            }
            .toolbarVisibility(unifier.isMinimized || unifier.usesWidePanel ? .hidden : .visible, for: .navigationBar)
            .toolbarVisibility(unifier.isMinimized ? .hidden : .visible, for: .bottomBar)
            .navigationDestination(for: UnifiedPath.self) { path in
                path.view()
                    .mapPanelBackground(unifier.displayMode == .panel)
                    .toolbarVisibility(unifier.isMinimized ? .hidden : .visible, for: .navigationBar, .bottomBar)
            }
        }
        .overlay(alignment: .top) {
            if unifier.displayMode == .sheet {
                UnifiedCollapsedBar()
                    .opacity(unifier.isMinimized ? 1.0 : 0.0)
                    .allowsHitTesting(unifier.isMinimized)
                    .accessibilityHidden(!unifier.isMinimized)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: unifier.isMinimized)
        .sheet(isPresented: $unifier.isSharedBuysDebugPresenting) {
            SharedBuysDebugView()
        }
        .sheet(isPresented: Binding(
            get: { unifier.isMyComiketPresenting && unifier.presentsMyComiketFromPanel },
            set: { unifier.isMyComiketPresenting = $0 }
        )) {
            MyComiketSheet()
                .presentationDetents([.large])
        }
        .circleToolsCover(isPanelHost: true)
        .customEventSheets(isFromPanel: true)
        .sharedMapSheets(host: .panel)
        .circleFinderSheet()
        .presentationBackgroundInteraction(.enabled)
        .presentationDetents([unifier.compactDetent, .height(360), .large], selection: $unifier.selectedDetent)
        .presentationContentInteraction(.scrolls)
        .interactiveDismissDisabled()
    }
}

private extension View {
    @ViewBuilder
    func mapPanelBackground(_ enabled: Bool) -> some View {
        if enabled {
            self
                .containerBackground(.clear, for: .navigation)
                .scrollContentBackground(.hidden)
                .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        } else {
            self
        }
    }
}
