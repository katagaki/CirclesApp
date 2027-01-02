import StoreKit
import SwiftUI
import TipKit
import AXiS

struct UnifiedView: View {

    @Environment(\.requestReview) var requestReview
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.verticalSizeClass) var verticalSizeClass
    @Environment(Authenticator.self) var authenticator
    @Environment(Events.self) var planner
    @Environment(Unifier.self) var unifier
    @Environment(Oasis.self) var oasis
    @Environment(CircleTools.self) var circleTools

    @Namespace var namespace

    @AppStorage(wrappedValue: false, "Review.IsPrompted", store: .standard) var hasReviewBeenPrompted: Bool
    @AppStorage(wrappedValue: 0, "Review.LaunchCount", store: .standard) var launchCount: Int

    var usesPanelLayout: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .regular
    }

    var displayMode: UnifiedDisplayMode {
        if usesPanelLayout { return .panel }
        if verticalSizeClass == .compact && UIDevice.current.userInterfaceIdiom == .phone {
            return .landscapeSheet
        }
        return .sheet
    }

    var mapLeadingPadding: CGFloat {
        unifier.panelDock == .left ? MapPanelLayout.sideClearance : 0
    }

    var mapTrailingPadding: CGFloat {
        unifier.panelDock == .right ? MapPanelLayout.sideClearance : 0
    }

    var mapBottomPadding: CGFloat {
        if unifier.usesSheet { return unifier.safeAreaHeight }
        return unifier.panelDock == .bottom ? unifier.panelLayout.bottomHeight + 2 * MapPanelLayout.margin : 0
    }

    var body: some View {
        @Bindable var unifier = unifier
        NavigationStack(path: $unifier.stackPath) {
            MapView()
                .navigationTitle("ViewTitle.Map")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(removing: .title)
                .toolbarBackgroundVisibility(usesPanelLayout ? .visible : .automatic, for: .navigationBar)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(.all, edges: usesPanelLayout ? [] : .top)
                .contentShape(.rect)
                .simultaneousGesture(TapGesture().onEnded { unifier.closeOfflineStatus() })
                .overlay(alignment: .top) {
                    UnifiedTopStatus()
                    .padding(.horizontal, 12.0)
                    .padding(.top, 8.0)
                }
                .safeAreaPadding(.leading, mapLeadingPadding)
                .safeAreaPadding(.trailing, mapTrailingPadding)
                .safeAreaPadding(.bottom, mapBottomPadding)
                .toolbar {
                    UnifiedToolbar(namespace: namespace)
                }
                .unifierPanel(namespace: namespace)
                .sheet(isPresented: Binding(
                    get: { unifier.isMyComiketPresenting && !unifier.presentsMyComiketFromPanel },
                    set: { unifier.isMyComiketPresenting = $0 }
                )) {
                    MyComiketSheet()
                        .presentationDetents([.large])
                }
                .circleToolsCover(isPanelHost: false)
                .onChange(of: unifier.isMyComiketPresenting) { _, isPresenting in
                    if !isPresenting {
                        circleTools.handleMyComiketDismissed()
                    }
                }
                .navigationDestination(for: UnifiedPath.self) { path in
                    path.view()
                        .safeAreaPadding(.leading, mapLeadingPadding)
                        .safeAreaPadding(.trailing, mapTrailingPadding)
                        .safeAreaPadding(.bottom, mapBottomPadding)
                }
        }
        .task {
            prepareTipKit()
            showReviewPromptIfLaunchedEnoughTimes()
        }
        .loginSheet()
        .customEventSheets(isFromPanel: false)
        .sharedMapSheets(host: .base)
        .dataLifecycle()
        .backupLifecycle()
        .urlSchemeHandler()
        .reachabilitySetup()
        #if DEBUG
        .debugOverlay()
        #endif
        .onChange(of: displayMode, initial: true) { _, newMode in
            unifier.updateDisplayMode(newMode)
        }
        .background {
            Color.clear
                .onGeometryChange(for: CGSize.self) { proxy in
                    proxy.size
                } action: { newValue in
                    unifier.windowSize = newValue
                }
                .ignoresSafeArea()
        }
        .overlay {
            if unifier.displayMode == .panel {
                GeometryReader { reader in
                    let layout = MapPanelLayout(
                        reader.size,
                        controlBottom: unifier.controlFrame.maxY - reader.frame(in: .global).minY
                    )
                    MovableMapPanel(layout: layout)
                        .onChange(of: layout, initial: true) { _, value in
                            unifier.panelLayout = value
                        }
                }
                .coordinateSpace(name: MovableMapPanel.coordinateSpace)
            }
        }
        .overlay {
            switch unifier.presentedControlMenu {
            case .date: DateSelectorMenu()
            case .hall: HallMinimapMenu()
            case .customEvent: CustomEventPickerMenu()
            case .customMap: CustomMapPickerMenu()
            case nil: EmptyView()
            }
        }
        .onChange(of: unifier.sheetPath) { _, newValue in
            if !newValue.isEmpty && !unifier.isPresenting {
                unifier.show()
            }
        }
        .alert("Alerts.OfflineMode.Enter.Title", isPresented: $unifier.isGoingToEnterOfflineMode) {
            Button("Shared.Cancel", role: .cancel) {
                unifier.show()
            }
            Button("More.EnterOfflineMode", action: enterOfflineMode)
        } message: {
            Text("Alerts.OfflineMode.Enter.Message")
        }
        .alert("Alerts.OfflineMode.Exit.Title", isPresented: $unifier.isGoingToExitOfflineMode) {
            Button("Shared.Cancel", role: .cancel) {
                unifier.show()
            }
            Button("More.ExitOfflineMode", action: exitOfflineMode)
        } message: {
            Text("Alerts.OfflineMode.Exit.Message")
        }
    }

    func prepareTipKit() {
        let hideAllTips = CommandLine.arguments.contains("-HidesAllTips")
        Task.detached(priority: .utility) {
            // Set by the AppStoreScreenshots UI test, so no tip covers a capture.
            if hideAllTips {
                Tips.hideAllTipsForTesting()
            }
            try? Tips.configure([
                .displayFrequency(.immediate),
                .datastoreLocation(.applicationDefault)
            ])
        }
    }

    func showReviewPromptIfLaunchedEnoughTimes() {
        launchCount += 1
        guard launchCount > 2, !hasReviewBeenPrompted else { return }
        Task {
            try? await Task.sleep(for: .seconds(8))
            guard authenticator.isReady, !authenticator.isAuthenticating, !oasis.isShowing else { return }
            requestReview()
            hasReviewBeenPrompted = true
        }
    }

    func enterOfflineMode() {
        unifier.close()
        authenticator.enterOfflineMode()
    }

    func exitOfflineMode() {
        unifier.close()
        authenticator.exitOfflineMode()
    }
}
