import AXiS
import BackgroundTasks
import Komponents
import ORBiT
import SwiftData
import SwiftUI

@main
struct CirclesApp: App {

    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    @Environment(\.scenePhase) private var scenePhase

    @State var orientation = Orientation()
    @State var authenticator: Authenticator
    @State var catalogCache = CatalogCache()
    @State var favorites = Favorites()
    @State var favoritesFilters = FavoritesFilters()
    @State var database: Database
    @State var imageCache = ImageCache()
    @State var planner: Events
    @State var oasis = Oasis()
    @State var selections = UserSelections()
    @State var mapper = Mapper()
    @State var unifier = Unifier()
    @State var backupManager = BackupManager()
    @State var sharedBuys = SharedBuysSession()
    @State var navigator = Navigator()
    @State var circleTools = CircleTools()
    @State var customEvents = CustomEventStore()

    @State var hasAppLaunchedForTheFirstTime: Bool = false

    init() {
        // Kick off keychain credential prefetch, reachability, and local catalog/map
        // prewarming immediately so they complete in parallel with first-frame setup.
        let auth = Authenticator()
        auth.setupReachability()
        _authenticator = State(initialValue: auth)

        let events = Events()
        _planner = State(initialValue: events)

        let db = Database()
        if !auth.isUsingWithoutAccount && events.activeEventNumber > 0 {
            let defaults = UserDefaults.standard
            let dateID = defaults.object(forKey: selectedDateKey) as? Int
            let mapID = defaults.object(forKey: selectedMapKey) as? Int
            let useHD = defaults.object(forKey: "Customization.UseHighResolutionMaps") as? Bool ?? true
            db.prewarm(
                eventNumber: events.activeEventNumber,
                selectedDateID: dateID,
                selectedMapID: mapID,
                useHighResolutionMaps: useHD
            )
        }
        _database = State(initialValue: db)
    }

    /// Lets a signed-out Simulator reach the member flows, which sit behind login.
    static var isSharedBuysDebugRoot: Bool {
        #if DEBUG
        CommandLine.arguments.contains("-SharedBuysDebugRoot")
        #else
        false
        #endif
    }

    private func consumeQuickAction() {
        guard !authenticator.isAuthenticating, let type = SceneDelegate.pendingQuickAction else { return }
        SceneDelegate.pendingQuickAction = nil
        guard let tool = CircleTool(shortcutType: type) else { return }
        circleTools.open(tool, closing: unifier)
    }

    var body: some Scene {
        WindowGroup {
            // Guest Mode is a different app, not a mode of this one: no catalog, so no
            // map, no browsing and no favourites. Chosen before UnifiedView is built so
            // the login sheet it carries never gets a chance to appear over the top.
            Group {
                if Self.isSharedBuysDebugRoot {
                    SharedBuysDebugView()
                } else {
                    unifiedShell()
                }
            }
            .onAppear {
                orientation.update()
                navigator.connectActivityButtons(database: database)
                sharedBuys.connectActivityButtons()
                sharedBuys.restoreAsync()
                appDelegate.onSharedBuysEvent = { token in
                    if let token {
                        sharedBuys.applyPushToken(token, environment: Self.pushEnvironment)
                    } else {
                        sharedBuys.connect()
                        sharedBuys.startBluetooth()
                    }
                }
                if let token = appDelegate.sharedBuysPushToken {
                    sharedBuys.applyPushToken(token, environment: Self.pushEnvironment)
                }
                circleTools.registerQuickActions()
                consumeQuickAction()
            }
            .onReceive(NotificationCenter.default.publisher(for: .circleToolsQuickAction)) { _ in
                consumeQuickAction()
            }
            .onChange(of: authenticator.isAuthenticating) {
                consumeQuickAction()
            }
            // The relay address is not compiled in, so `restore()` holds its connect until
            // this lands. Outside the shell branch above so a guest — who has no
            // `UnifiedView` and no login — is configured too.
            .task(priority: .utility) {
                let config = await RemoteConfigProvider.shared.fetchRelayConfig()
                #if DEBUG
                // Development-signed builds cannot attest, so they stay on `npm run dev`.
                let relayBaseURL: String? = nil
                #else
                // The AppStoreScreenshots UI test points a Release build at `npm run dev`,
                // since a simulator cannot attest to the production relay.
                let relayBaseURL = UserDefaults.standard.string(forKey: "SharedBuysRelayURL")
                    ?? config?.baseURL
                #endif
                sharedBuys.applyRelayConfig(
                    baseURL: relayBaseURL,
                    isFeatureEnabled: config?.isFeatureEnabled ?? true
                )
                if !sharedBuys.isFeatureEnabled && unifier.current == .buys {
                    unifier.current = authenticator.isUsingWithoutAccount ? .favorites : .circles
                }
            }
            // The cached favourites need neither a login nor the catalog, so they load
            // straight away instead of waiting for the rest of launch.
            .task(priority: .userInitiated) {
                if !authenticator.isUsingWithoutAccount {
                    await favorites.loadFromCache()
                    await favorites.loadCorporateFavorites(eventNumber: planner.activeEventNumber)
                }
            }
            .onRotate { newOrientation in
                orientation.update(to: newOrientation)
            }
        }
        .modelContainer(sharedModelContainer)
        .environment(orientation)
        .environment(authenticator)
        .environment(catalogCache)
        .environment(favorites)
        .environmentObject(favoritesFilters)
        .environment(\.favoritesFilters, favoritesFilters)
        .environment(database)
        .environment(imageCache)
        .environment(planner)
        .environment(oasis)
        .environment(selections)
        .environment(mapper)
        .environment(unifier)
        .environment(backupManager)
        .environment(sharedBuys)
        .environment(navigator)
        .environment(circleTools)
        .environment(customEvents)
        .onChange(of: scenePhase) { _, newValue in
            if !hasAppLaunchedForTheFirstTime {
                hasAppLaunchedForTheFirstTime = true
            } else {
                switch newValue {
                case .active:
                    authenticator.enforceOfflineModeExpiry()
                    if !authenticator.isOfflineModeActive
                        && !authenticator.isUsingWithoutAccount
                        && authenticator.token != nil && authenticator.onlineState == .online {
                        if authenticator.shouldProactivelyRefresh {
                            Task {
                                await authenticator.refreshAuthenticationToken()
                            }
                        }
                    }
                case .background:
                    registerBackgroundRefreshTask()
                default: break
                }
            }
        }
        .onChange(of: authenticator.code) { _, newValue in
            if newValue != nil {
                Task {
                    await authenticator.getAuthenticationToken()
                }
            }
        }
        .onChange(of: planner.participation) {
            planner.participationUserDefault = planner.participation
        }
        .onChange(of: planner.activeEventNumber) {
            selections.resetSelections()
            Task {
                await favorites.loadCorporateFavorites(eventNumber: planner.activeEventNumber)
            }
        }
        .backgroundTask(.appRefresh("RefreshAuthToken")) {
            await authenticator.refreshAuthenticationTokenInBackground()
            await registerBackgroundRefreshTask()
        }
    }

    private static var pushEnvironment: String {
        #if DEBUG
        "sandbox"
        #else
        "production"
        #endif
    }

    func registerBackgroundRefreshTask() {
        let request = BGAppRefreshTaskRequest(identifier: "RefreshAuthToken")
        #if DEBUG
        request.earliestBeginDate = .now.addingTimeInterval(15)
        #else
        request.earliestBeginDate = max(
            .now.addingTimeInterval(15 * 60),
            min(
                .now.addingTimeInterval(16 * 3600),
                authenticator.tokenExpiryDate.addingTimeInterval(-6 * 3600)
            )
        )
        #endif
        try? BGTaskScheduler.shared.submit(request)
    }

    @ViewBuilder
    func unifiedShell() -> some View {
        UnifiedView()
            .progressAlert(
                isModal: .constant(true),
                isShowing: $oasis.isShowing,
                headerText: $oasis.headerText,
                bodyText: $oasis.bodyText,
                progress: $oasis.progress
            )
            .sheet(isPresented: Binding(
                get: { unifier.pendingAttachmentData != nil },
                set: { if !$0 { unifier.pendingAttachmentData = nil } }
            )) {
                unifier.show()
            } content: {
                if let data = unifier.pendingAttachmentData {
                    AttachProductListView(imageData: data)
                }
            }
            .onChange(of: unifier.pendingAttachmentData) { _, newValue in
                if newValue != nil {
                    unifier.hide()
                }
            }
            .circleFinderHandler()
            .onHandLifecycle()
    }
}
