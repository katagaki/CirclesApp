import Observation
import ORBiT
import SwiftUI
import AXiS

enum UnifiedDisplayMode {
    case sheet
    case panel
}

enum UnifiedControlMenu {
    case date
    case hall
    case customEvent
    case customMap
}

@Observable
class Unifier {

    var displayMode: UnifiedDisplayMode = .sheet

    var isPresenting: Bool = false
    var windowSize: CGSize = .zero
    var panel = MapPanelState()
    var panelLayout = MapPanelLayout(.zero)
    var isDraggingPanel = false

    var panelDock: MapPanelPlacement? {
        guard displayMode == .panel, !panel.isMinimized else { return nil }
        return panelLayout.placement(for: panel.placement)
    }

    var usesWidePanel: Bool {
        displayMode == .panel && !isDraggingPanel && panelLayout.viewport.width >= 680
            && panelLayout.placement(for: panel.placement) == .bottom
    }

    var showsPanelFilterTitles: Bool {
        !usesWidePanel || panelLayout.viewport.width >= 924
    }

    @MainActor
    init() {}

    private static var tabs: [UnifiedPath] { [.circles, .favorites, .buys, .navi] }
    private static let tabKey = "Unifier.LastTab"

    var current: UnifiedPath? = Unifier.lastTab {
        didSet {
            guard let current, Self.tabs.contains(current) else { return }
            UserDefaults.standard.set(current.id, forKey: Self.tabKey)
        }
    }

    private static var lastTab: UnifiedPath {
        let id = UserDefaults.standard.string(forKey: tabKey)
        return tabs.first { $0.id == id } ?? .circles
    }
    var selectedDetent: PresentationDetent = .height(360)
    var isMinimized: Bool {
        displayMode == .sheet && selectedDetent != .height(360) && selectedDetent != .large
    }
    let compactBarHeight: CGFloat = 88.0
    var compactDetent: PresentationDetent {
        .height(compactBarHeight)
    }
    var safeAreaHeight: CGFloat {
        if !isPresenting {
            return 0
        } else {
            var height: CGFloat = .zero
            if selectedDetent == .height(360) {
                height = 360.0
            } else if selectedDetent != .large {
                height = compactBarHeight
            }
            return max(0.0, height - 60.0) + 20.0
        }
    }

    var stackPath: [UnifiedPath] = []

    var sheetPath: [UnifiedPath] = []

    // Other sheets
    var isMyComiketPresenting: Bool = false
    var presentsMyComiketFromPanel: Bool {
        displayMode == .sheet && isPresenting
    }
    var isSharedBuysDebugPresenting: Bool = false

    // Custom event sheets (accountless mode)
    var pendingMapImportPicker: MapImportPickerType?
    var isMapFileImporterPresenting: Bool = false
    var isMapPhotoPickerPresenting: Bool = false
    var pendingMapImportSource: MapImportSource?
    var addCircleRequest: AddCircleRequest?
    var mapEditRequest: MapEditRequest?
    var sharedMapImportRequest: SharedMapImportRequest?
    var eventToShare: CustomEvent?
    var isCustomMapRequiredAlertPresented: Bool = false

    // Date and hall menus, drawn as overlays so the panel stays open
    var presentedControlMenu: UnifiedControlMenu?
    var controlFrame: CGRect = .zero

    var pendingAttachmentData: Data?

    var isGoingToEnterOfflineMode: Bool = false
    var isGoingToExitOfflineMode: Bool = false
    var isOfflineStatusExpanded: Bool = false
    var topStatusInset: CGFloat = 0.0

    var isSearchRequested: Bool = false

    var shouldUpdateData: Bool = false
    var didDataUpdateFail: Bool = false
    var isDataReady: Bool = false

    var animatesReload: Bool = true

    @MainActor
    func openMapFile(_ url: URL) {
        eventToShare = nil
        if url.isSharedMap {
            sharedMapImportRequest = SharedMapImportRequest(source: .file(url))
        } else {
            pendingMapImportSource = .file(url)
        }
    }

    @MainActor
    func openMapLink(_ address: MapLinkAddress) {
        eventToShare = nil
        sharedMapImportRequest = SharedMapImportRequest(source: .link(address))
    }

    @MainActor
    func openGalleryMap(id: String) {
        eventToShare = nil
        sharedMapImportRequest = SharedMapImportRequest(source: .gallery(id: id))
    }

    @MainActor
    func showCustomEvents(authenticator: Authenticator, sharedBuys: SharedBuysSession) async {
        guard !authenticator.isUsingWithoutAccount else { return }
        sheetPath = []
        try? await Task.sleep(for: .seconds(0.4))
        sharedBuys.isGuest = false
        authenticator.enterWithoutAccount()
    }

    @MainActor
    func share(_ event: CustomEvent) {
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            eventToShare = event
        }
    }

    @MainActor
    func show(animated: Bool = true) {
        if current == nil {
            current = .circles
        }
        // Only set isPresented in sheet mode, the iPad panel is always visible
        if displayMode == .sheet {
            // Don't show unified sheet while attachment search is open
            guard pendingAttachmentData == nil else { return }
            if animated {
                self.isPresenting = true
            } else {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    self.isPresenting = true
                }
            }
        }
    }

    var minimizedCircle: ComiketCircle? {
        switch sheetPath.last ?? current {
        case .circleDetail(let circle): circle
        case .namespacedCircleDetail(let circle, _, _, _): circle
        default: nil
        }
    }

    @MainActor
    func toggleOfflineStatus() {
        withAnimation(.smooth.speed(2.0)) {
            isOfflineStatusExpanded.toggle()
        }
    }

    @MainActor
    func closeOfflineStatus() {
        guard isOfflineStatusExpanded else { return }
        toggleOfflineStatus()
    }

    @MainActor
    func expand() {
        if displayMode == .panel {
            panel.isMinimized = false
        } else if isMinimized {
            selectedDetent = .height(360)
        }
    }

    @MainActor
    func requestSearch() {
        if current != .circles {
            current = .circles
        }
        expand()
        isSearchRequested = true
    }

    @MainActor
    func hide() {
        // Only hide in sheet mode, the iPad panel is always visible
        if displayMode == .sheet {
            self.isPresenting = false
        }
    }

    @MainActor
    func close() {
        if displayMode == .sheet {
            self.isPresenting = false
        }
        panel.isMinimized = false
        self.current = nil
        self.sheetPath = []
    }

    @MainActor
    @ViewBuilder
    func view() -> some View {
        if current != nil {
            current?.view()
                .opacity(self.isMinimized ? 0.0 : 1.0)
                .animation(.easeInOut(duration: 0.2), value: selectedDetent)
        } else {
            EmptyView()
        }
    }

    @MainActor
    func append(_ newPath: UnifiedPath) {
        if displayMode == .panel { expand() }
        if self.current != nil {
            self.sheetPath.append(newPath)
            if displayMode == .sheet {
                self.isPresenting = true
            }
        } else {
            self.current = newPath
            self.show()
        }
    }

    @MainActor
    func updateDisplayMode(_ newMode: UnifiedDisplayMode) {
        guard newMode != displayMode else { return }
        let wasMinimized = isMinimized
        displayMode = newMode
        isDraggingPanel = false
        switch newMode {
        case .sheet:
            selectedDetent = panel.isMinimized ? compactDetent : .height(360)
            show()
        case .panel:
            panel.isMinimized = wasMinimized
            isPresenting = false
            selectedDetent = .height(360)
            if current == nil {
                current = .circles
            }
        }
    }
}
