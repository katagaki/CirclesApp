import AXiS
import SwiftUI

struct UnifiedPanel: View {

    @Environment(Unifier.self) var unifier
    @Environment(Navigator.self) private var navigator
    @State private var visibleCircle: ComiketCircle?

    private var showsSummary: Bool {
        guard unifier.isMinimized else { return false }
        if !unifier.isLandscapeSheet || !unifier.sheetPath.isEmpty { return true }
        return unifier.current == .navi && navigator.isActive
    }

    var body: some View {
        @Bindable var unifier = unifier
        NavigationStack(path: $unifier.sheetPath) {
            ZStack {
                if !unifier.isDataReady {
                    ProgressView()
                } else {
                    unifier.view()
                }
            }
            .mapPanelBackground(unifier.usesPanelToolbar)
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
                    .mapPanelBackground(unifier.usesPanelToolbar)
                    .toolbarVisibility(unifier.isMinimized ? .hidden : .visible, for: .navigationBar, .bottomBar)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            if width > 0 { unifier.sheetLayout.width = width }
        }
        .onPreferenceChange(PanelCircle.self) { visibleCircle = $0 }
        .opacity(showsSummary ? 0 : 1)
        .accessibilityHidden(showsSummary)
        .allowsHitTesting(!showsSummary)
        .overlay(alignment: .top) {
            if showsSummary {
                UnifiedCollapsedBar(circle: visibleCircle ?? unifier.minimizedCircle)
            }
        }
        .onChange(of: unifier.isLandscapeExpanded) {
            if unifier.isLandscapeExpanded { unifier.presentedControlMenu = nil }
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
        .presentationBackgroundInteraction(
            .enabled(upThrough: unifier.isLandscapeSheet ? unifier.compactDetent : .large)
        )
        .presentationDetents(unifier.sheetDetents, selection: $unifier.selectedDetent)
        .background {
            if unifier.isLandscapeSheet {
                LandscapeSheetSize(window: unifier.windowSize)
            }
        }
        .presentationDragIndicator(unifier.isLandscapeSheet ? .visible : .automatic)
        .presentationContentInteraction(.scrolls)
        .interactiveDismissDisabled()
    }
}

private extension View {
    func mapPanelBackground(_ enabled: Bool) -> some View {
        self
            .containerBackground(for: .navigation) {
                if enabled { Color.clear }
            }
            .scrollContentBackground(enabled ? .hidden : .automatic)
            .toolbarBackgroundVisibility(enabled ? .hidden : .automatic, for: .navigationBar)
    }
}
