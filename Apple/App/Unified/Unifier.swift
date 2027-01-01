import Observation
import ORBiT
import SwiftUI
import AXiS

enum UnifiedDisplayMode {
    case sheet
    case landscapeSheet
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

    private(set) var displayMode: UnifiedDisplayMode = .sheet
    var usesSheet: Bool { displayMode != .panel }
    var isLandscapeSheet: Bool { displayMode == .landscapeSheet }
    var usesPanelToolbar: Bool { displayMode != .sheet }
    var sheetLayout = MapSheetLayout()
    private var portraitDetent = MapSheetLayout.reading

    var tabStyle: MapSheetLayout.Tabs {
        guard isLandscapeSheet else { return .labels }
        return sheetLayout.tabs(collapsed: isMinimized, selection: current)
    }

    var isLandscapeBar: Bool { isLandscapeSheet && isMinimized }
    var isLandscapeExpanded: Bool { isLandscapeSheet && isPresenting && !isMinimized }

    var sheetDetents: Set<PresentationDetent> {
        isLandscapeSheet ? [compactDetent, .large] : [compactDetent, MapSheetLayout.reading, .large]
    }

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
        if isLandscapeSheet { return true }
        return displayMode == .panel && !isDraggingPanel && panelLayout.viewport.width >= 680
            && panelLayout.placement(for: panel.placement) == .bottom
    }

    var showsPanelFilterTitles: Bool {
        !isLandscapeSheet && (!usesWidePanel || panelLayout.viewport.width >= 924)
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

    var selectedDetent = MapSheetLayout.reading
    var isMinimized: Bool { usesSheet && selectedDetent == compactDetent }
    var compactBarHeight: CGFloat { MapSheetLayout.barHeight }
    var compactDetent: PresentationDetent { MapSheetLayout.bar }

    var safeAreaHeight: CGFloat {
        guard isPresenting else { return 0 }
        if isLandscapeSheet { return isMinimized ? compactBarHeight - 20 : 0 }
        if selectedDetent == MapSheetLayout.reading { return MapSheetLayout.readingHeight - 40 }
        return isMinimized ? compactBarHeight - 40 : 20
    }

    var availableMenuHeight: CGFloat {
        let bottomReserve: CGFloat
        if usesSheet && isPresenting {
            bottomReserve = isMinimized ? compactBarHeight + 40 : MapSheetLayout.readingHeight + 50
        } else {
            bottomReserve = 48
        }
        return windowSize.height - controlFrame.minY - bottomReserve
    }

    var stackPath: [UnifiedPath] = []

    var sheetPath: [UnifiedPath] = []

    // Other sheets
    var isMyComiketPresenting: Bool = false
    var presentsMyComiketFromPanel: Bool {
        usesSheet && isPresenting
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
    var mapActionsFrame: CGRect = .zero

    var availableMenuWidth: CGFloat {
        let span = mapActionsFrame.minX > controlFrame.minX
            ? mapActionsFrame.minX - controlFrame.minX
            : controlFrame.maxX - mapActionsFrame.maxX
        return max(0, span - 12)
    }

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
        if usesSheet {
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
            presentedControlMenu = nil
            selectedDetent = isLandscapeSheet ? .large : MapSheetLayout.reading
        }
    }

    @MainActor
    func revealMap() {
        if isLandscapeSheet {
            selectedDetent = compactDetent
        } else if selectedDetent == .large {
            selectedDetent = MapSheetLayout.reading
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
        if usesSheet {
            self.isPresenting = false
        }
    }

    @MainActor
    func close() {
        if usesSheet {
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
        } else {
            EmptyView()
        }
    }

    @MainActor
    func append(_ newPath: UnifiedPath) {
        expand()
        show()
        sheetPath.append(newPath)
    }

    @MainActor
    func updateDisplayMode(_ newMode: UnifiedDisplayMode) {
        guard newMode != displayMode else { return }
        let previous = displayMode
        let wasMinimized = isMinimized
        displayMode = newMode
        presentedControlMenu = nil
        isDraggingPanel = false
        if newMode == .panel {
            panel.isMinimized = wasMinimized
            isPresenting = false
            selectedDetent = MapSheetLayout.reading
            if current == nil { current = .circles }
        } else if previous == .panel {
            portraitDetent = panel.isMinimized ? compactDetent : MapSheetLayout.reading
            selectedDetent = isLandscapeSheet ? compactDetent : portraitDetent
            show()
        } else if isLandscapeSheet {
            portraitDetent = selectedDetent
            selectedDetent = portraitDetent == .large ? .large : compactDetent
        } else {
            selectedDetent = portraitDetent
        }
    }
}
