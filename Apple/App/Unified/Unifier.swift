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

enum SidebarPosition {
    case leading
    case trailing
}

@Observable
class Unifier {

    var displayMode: UnifiedDisplayMode = .sheet

    var isPresenting: Bool = false
    var sidebarPosition: SidebarPosition = .leading

    var windowSize: CGSize = .zero
    var isPanelSideDocked: Bool {
        windowSize.width > windowSize.height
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
        displayMode == .sheet && selectedDetent == compactDetent
    }
    let compactBarHeight: CGFloat = 88.0
    var compactDetent: PresentationDetent {
        .height(compactBarHeight)
    }
    let shortSheetHeight: CGFloat = 224.0
    var shortDetent: PresentationDetent {
        .height(shortSheetHeight)
    }
    let tallSheetHeight: CGFloat = 560.0
    var tallDetent: PresentationDetent {
        .height(tallSheetHeight)
    }
    var sheetDetents: Set<PresentationDetent> {
        [compactDetent, shortDetent, .height(360), tallDetent, .large]
    }
    var safeAreaHeight: CGFloat {
        if !isPresenting {
            return 0
        } else {
            let height: CGFloat = switch selectedDetent {
            case .large: .zero
            case tallDetent: tallSheetHeight
            case .height(360): 360.0
            case shortDetent: shortSheetHeight
            default: compactBarHeight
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
    var presentedControlMenu: UnifiedControlMenu? {
        didSet {
            if presentedControlMenu != nil { lowerToStandardHeight() }
        }
    }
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
        guard displayMode == .sheet, isMinimized || selectedDetent == shortDetent else { return }
        selectedDetent = .height(360)
    }

    func lowerToStandardHeight() {
        guard selectedDetent == tallDetent || selectedDetent == .large else { return }
        selectedDetent = .height(360)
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

    func toggleSidebarPosition() {
        withAnimation(.smooth.speed(2.0)) {
            sidebarPosition = sidebarPosition == .leading ? .trailing : .leading
        }
    }

    @MainActor
    func updateDisplayMode(_ newMode: UnifiedDisplayMode) {
        guard newMode != displayMode else { return }
        displayMode = newMode
        switch newMode {
        case .sheet:
            show()
        case .panel:
            isPresenting = false
            selectedDetent = .height(360)
            if current == nil {
                current = .circles
            }
        }
    }
}
