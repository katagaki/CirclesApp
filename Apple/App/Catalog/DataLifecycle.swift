import SwiftUI
import RADiUS
import AXiS

struct DataLifecycleModifier: ViewModifier {

    @Environment(Authenticator.self) var authenticator
    @Environment(BackupManager.self) var backupManager
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Favorites.self) var favorites
    @Environment(Database.self) var database
    @Environment(ImageCache.self) var imageCache
    @Environment(Oasis.self) var oasis
    @Environment(Events.self) var planner
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    @State var isReloadingData: Bool = false
    @State var isDownloadConfirmationShowing: Bool = false
    @State var estimatedDownloadSize: String = ""
    @State var pendingDownloadEvent: WebCatalogEvent.Response.Event?
    @State var pendingDownloadShouldResetSelections: Bool = true
    @State var isInitialDownload: Bool = false
    @State var previousEventNumber: Int?
    @State var isRevertingEvent: Bool = false
    @State var isUpdatingData: Bool = false
    @State var isOfflineModeDownloadAlertShowing: Bool = false
    @State var isDownloadFailedAlertShowing: Bool = false
    @State var pendingCorporateDownloadEvent: WebCatalogEvent.Response.Event?
    @State var pendingCorporateDownloadInfo: WebCatalogDatabase?
    @State var isCorporateDownloadPromptShowing: Bool = false
    @State var isCorporateDownloadFailedAlertShowing: Bool = false

    @AppStorage(wrappedValue: false, "Database.Initialized") var isDatabaseInitialized: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: authenticator.isReady, initial: true) { _, newValue in
                if newValue && !authenticator.isAuthenticating {
                    reloadData(animated: false)
                }
            }
            .onChange(of: authenticator.isAuthenticating) { _, newValue in
                if newValue {
                    unifier.isDataReady = false
                }
            }
            .onChange(of: authenticator.didFinishAuthenticating) { _, newValue in
                if newValue {
                    authenticator.didFinishAuthenticating = false
                    if !authenticator.isAuthenticating && (authenticator.token != nil || authenticator.isUsingWithoutAccount) {
                        reloadData(shouldResetSelections: true, animated: false)
                    }
                }
            }
            .onChange(of: authenticator.isUsingWithoutAccount) { _, isAccountless in
                if authenticator.isReady && !authenticator.isAuthenticating {
                    if isAccountless && (unifier.current == .circles || unifier.current == nil) {
                        unifier.current = .favorites
                    }
                    reloadData(shouldResetSelections: true, animated: false, keepSheetPresented: true)
                }
            }
            .onChange(of: customEvents.revision) { _, _ in
                if authenticator.isUsingWithoutAccount && !authenticator.isAuthenticating {
                    Task { await reloadCustomEventData(preserveSelections: true) }
                }
            }
            .onChange(of: unifier.shouldUpdateData) { _, newValue in
                if newValue {
                    unifier.shouldUpdateData = false
                    updateData()
                }
            }
            .onChange(of: planner.activeEventNumber) { oldValue, _ in
                if authenticator.isUsingWithoutAccount { return }
                if isRevertingEvent {
                    isRevertingEvent = false
                    return
                }
                if oldValue != -1 && oldValue < 100_000 {
                    previousEventNumber = oldValue
                    database.disconnect()
                    planner.activeEventNumberUserDefault = planner.activeEventNumber
                    planner.updateActiveEvent(onlineState: authenticator.effectiveOnlineState)
                    reloadData(forceDownload: false, shouldResetSelections: true)
                }
            }
            .alert("Alerts.DownloadConfirmation.Title", isPresented: $isDownloadConfirmationShowing) {
                downloadConfirmationActions()
            } message: {
                Text("Alerts.DownloadConfirmation.Message \(estimatedDownloadSize)")
            }
            .alert("Alerts.DownloadFailed.Title", isPresented: $isDownloadFailedAlertShowing) {
                downloadFailedActions()
            } message: {
                Text("Alerts.DownloadFailed.Message")
            }
            .alert("Alerts.OfflineMode.Download.Title", isPresented: $isOfflineModeDownloadAlertShowing) {
                Button("Shared.OK", role: .cancel) {
                    revertToPreviousEvent()
                }
            } message: {
                Text("Alerts.OfflineMode.Download.Message")
            }
            .alert("Alerts.CorporateDownload.Title", isPresented: $isCorporateDownloadPromptShowing) {
                Button("Shared.Download") {
                    startPendingCorporateDownload()
                }
                Button("Shared.NotNow", role: .cancel) {
                    dismissCorporateDownloadPrompt()
                }
            } message: {
                Text("Alerts.CorporateDownload.Message")
            }
            .alert("Alerts.DownloadFailed.Title", isPresented: $isCorporateDownloadFailedAlertShowing) {
                Button("Shared.Retry") {
                    startPendingCorporateDownload()
                }
                Button("Shared.Cancel", role: .cancel) {
                    pendingCorporateDownloadEvent = nil
                    pendingCorporateDownloadInfo = nil
                    unifier.show()
                }
            } message: {
                Text("Alerts.DownloadFailed.Message")
            }
    }

    @ViewBuilder
    func downloadConfirmationActions() -> some View {
        Button("Shared.Download") {
            startPendingDownload()
        }
        if !isInitialDownload {
            Button("Shared.Cancel", role: .cancel) {
                revertToPreviousEvent()
            }
        }
    }

    @ViewBuilder
    func downloadFailedActions() -> some View {
        Button("Shared.Retry") {
            startPendingDownload()
        }
        if !isInitialDownload {
            Button("Shared.Cancel", role: .cancel) {
                revertToPreviousEvent()
            }
        }
    }
}

extension DataLifecycleModifier {

    func startPendingDownload() {
        guard let event = pendingDownloadEvent else { return }
        if isUpdatingData {
            database.reset()
            database.delete(event: event)
        }
        isReloadingData = true
        oasis.open {
            Task.detached {
                let didLoad = await loadDataFromDatabase(for: event)
                await MainActor.run {
                    if didLoad {
                        isUpdatingData = false
                        finishReload(shouldResetSelections: pendingDownloadShouldResetSelections)
                    } else if isUpdatingData {
                        isUpdatingData = false
                        finishReload(shouldResetSelections: false)
                        unifier.didDataUpdateFail = true
                    } else {
                        oasis.close()
                        isReloadingData = false
                        isDownloadFailedAlertShowing = true
                    }
                }
            }
        }
    }

    func revertToPreviousEvent() {
        if let previousEventNumber {
            isRevertingEvent = true
            planner.activeEventNumber = previousEventNumber
            planner.activeEventNumberUserDefault = previousEventNumber
            planner.updateActiveEvent(onlineState: authenticator.effectiveOnlineState)
            if let activeEvent = planner.activeEvent {
                database.prepare(for: activeEvent)
            }
        }
        finishReload(shouldResetSelections: false)
    }

    func updateData() {
        guard !isReloadingData, !authenticator.isOfflineModeActive,
              let activeEvent = planner.activeEvent else { return }
        isReloadingData = true
        unifier.isDataReady = false
        isUpdatingData = true
        pendingDownloadEvent = activeEvent
        pendingDownloadShouldResetSelections = true
        isInitialDownload = false
        startPendingDownload()
    }

    func confirmDownload(of event: WebCatalogEvent.Response.Event) async {
        let token = authenticator.token ?? OpenIDToken()
        let totalBytes = await database.fetchDownloadSizes(for: event, authToken: token)
        let sizeString: String
        if let totalBytes {
            sizeString = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
        } else {
            sizeString = String(localized: "Shared.Unknown")
        }
        pendingDownloadEvent = event
        estimatedDownloadSize = sizeString
        isDownloadConfirmationShowing = true
    }

    func reloadData(
        forceDownload: Bool = false,
        shouldResetSelections: Bool = false,
        animated: Bool = true,
        keepSheetPresented: Bool = false
    ) {
        if authenticator.isUsingWithoutAccount {
            unifier.isDataReady = false
            Task {
                await reloadCustomEventData(preserveSelections: !shouldResetSelections, animated: animated)
            }
            return
        }
        if !isReloadingData {
            isReloadingData = true
            unifier.isDataReady = false
            unifier.animatesReload = animated
            isCorporateDownloadPromptShowing = false
            isCorporateDownloadFailedAlertShowing = false
            pendingCorporateDownloadEvent = nil
            pendingCorporateDownloadInfo = nil
            database.reset()
            if forceDownload {
                isDatabaseInitialized = false
            }
            if !keepSheetPresented {
                unifier.hide()
            }

            Task {
                if planner.activeEventNumber >= 100_000 {
                    planner.restorePersistedEventNumber()
                }
                if let authToken = authenticator.token {
                    await planner.prepare(authToken: authToken)
                }
                planner.updateActiveEvent(onlineState: authenticator.effectiveOnlineState)
                let activeEvent = planner.activeEvent

                if let activeEvent {
                    if !database.isDownloaded(for: activeEvent) {
                        if unifier.isPresenting {
                            unifier.hide()
                            try? await Task.sleep(for: .seconds(0.5))
                        }
                        if authenticator.isOfflineModeActive {
                            isOfflineModeDownloadAlertShowing = true
                        } else {
                            pendingDownloadShouldResetSelections = shouldResetSelections
                            isInitialDownload = !isDatabaseInitialized
                            await confirmDownload(of: activeEvent)
                        }
                    } else {
                        await loadDataFromDatabase(for: activeEvent)
                        finishReload(shouldResetSelections: shouldResetSelections)
                        checkCorporateDownloadPrompt(for: activeEvent)
                    }
                } else {
                    finishReload(shouldResetSelections: shouldResetSelections)
                }
            }
        }
    }

    @MainActor
    func reloadCustomEventData(preserveSelections: Bool, animated: Bool = true) async {
        unifier.animatesReload = animated
        if unifier.current == .circles || unifier.current == nil {
            unifier.current = .favorites
        }

        guard let event = customEvents.activeEvent else {
            database.reset()
            selections.resetSelections()
            selections.date = nil
            selections.map = nil
            favorites.applyCustomCircles([])
            favorites.circles = [:]
            unifier.isDataReady = true
            if !authenticator.isAuthenticating {
                unifier.show(animated: animated)
            }
            return
        }

        let isSameEvent = planner.activeEventNumber == event.eventNumber
        let requestedMapID = customEvents.pendingMapID
        customEvents.pendingMapID = nil
        let targetMapID = requestedMapID ?? (preserveSelections && isSameEvent ? selections.map?.id : nil)
        let previousDayID = preserveSelections && isSameEvent ? selections.date?.id : nil

        await customEvents.ensureDatabasesExist(for: event)
        await database.prepareCustomEvent(
            textDatabaseURL: customEvents.textDatabaseURL(for: event.eventNumber),
            imageDatabaseURL: customEvents.imageDatabaseURL(for: event.eventNumber)
        )

        planner.activeEventNumber = event.eventNumber
        planner.isActiveEventLatest = true
        favorites.applyCustomCircles(event.circles)

        let maps = database.maps()
        let dates = database.dates()
        if let targetMapID, let matchingMap = maps.first(where: { $0.id == targetMapID }) {
            selections.map = matchingMap
        } else {
            selections.map = maps.first
        }

        if let currentMap = selections.map,
           let customMap = event.maps.first(where: { $0.id == currentMap.id }),
           let mapDate = dates.first(where: { $0.id == customMap.dayID }) {
            selections.date = mapDate
        } else if let previousDayID, let matchingDate = dates.first(where: { $0.id == previousDayID }) {
            selections.date = matchingDate
        } else {
            selections.date = dates.first
        }

        customEvents.loadedRevision = customEvents.revision

        unifier.isDataReady = true
        if !authenticator.isAuthenticating {
            unifier.show(animated: animated)
        }
    }

    @MainActor
    func finishReload(shouldResetSelections: Bool = false) {
        oasis.close()

        if shouldResetSelections {
            selections.resetSelections()
        }

        // Set initial selections
        if shouldResetSelections || selections.date == nil {
            selections.date = selections.fetchDefaultDateSelection(database: database)
        }
        if shouldResetSelections || selections.map == nil {
            selections.map = selections.fetchDefaultMapSelection(database: database)
        }

        if !authenticator.isAuthenticating && backupManager.restorablePID == nil {
            unifier.show(animated: unifier.animatesReload)
        }
        isReloadingData = false
        unifier.isDataReady = true
        Task.detached(priority: .utility) {
            await loadImages()
        }
        Task.detached(priority: .utility) {
            await imageCache.loadFromDisk()
            await loadFavorites()
        }
    }

    @discardableResult
    func loadDataFromDatabase(for activeEvent: WebCatalogEvent.Response.Event? = nil) async -> Bool {
        UIApplication.shared.isIdleTimerDisabled = true

        let token = authenticator.token ?? OpenIDToken()

        if let activeEvent {
            if !database.isDownloaded(for: activeEvent) {
                await oasis.setHeaderText("Shared.LoadingHeader.Download")
                await oasis.setBodyText("Loading.DownloadTextDatabase")
                await database.downloadTextDatabase(for: activeEvent, authToken: token) { progress in
                    await oasis.setProgress(progress)
                }
                await oasis.setBodyText("Loading.DownloadImageDatabase")
                await database.downloadImageDatabase(for: activeEvent, authToken: token) { progress in
                    await oasis.setProgress(progress)
                }
                if !database.isDownloaded(for: activeEvent) {
                    UIApplication.shared.isIdleTimerDisabled = false
                    return false
                }
                await oasis.setBodyText("Loading.DownloadCorporateDatabase")
                await database.refreshCorporateDatabase(for: activeEvent, authToken: token) { progress in
                    await oasis.setProgress(progress)
                }
                database.clearDecodedImages()
            } else {
                await database.prepareAsync(for: activeEvent)
                if !authenticator.isOfflineModeActive && database.hasCorporateData {
                    Task {
                        await database.refreshCorporateDatabase(for: activeEvent, authToken: token)
                    }
                }
            }

            if oasis.isShowing {
                await oasis.setBodyText("Loading.Database")
            }
            await database.prepareIndexes(for: activeEvent)
            selections.reloadData(database: database)

            if oasis.isShowing {
                await oasis.setHeaderText("Shared.LoadingHeader.Initial")
            }

            if !isDatabaseInitialized {
                imageCache.clear()
                isDatabaseInitialized = true
            }
        }

        UIApplication.shared.isIdleTimerDisabled = false
        return true
    }

    func loadImages() async {
        async let common: Void = database.loadCommonImages()
        async let circles: Void = database.loadCircleImages()
        _ = await (common, circles)
    }

    func loadFavorites() async {
        await favorites.loadFromCache()
        if !authenticator.isOfflineModeActive {
            await favorites.refresh(authToken: authenticator.token)
        }
    }

    private func corporatePromptDismissedKey(for eventNumber: Int) -> String {
        "Corporate.DismissedDownloadPrompt.\(eventNumber)"
    }

    private func hasDismissedCorporatePrompt(for eventNumber: Int) -> Bool {
        UserDefaults.standard.bool(forKey: corporatePromptDismissedKey(for: eventNumber))
    }

    private func markCorporatePromptDismissed(for eventNumber: Int) {
        UserDefaults.standard.set(true, forKey: corporatePromptDismissedKey(for: eventNumber))
    }

    @MainActor
    func checkCorporateDownloadPrompt(for event: WebCatalogEvent.Response.Event) {
        guard !authenticator.isOfflineModeActive,
              !authenticator.isAuthenticating,
              backupManager.restorablePID == nil,
              !database.hasCorporateData,
              !hasDismissedCorporatePrompt(for: event.number),
              !isCorporateDownloadPromptShowing,
              let token = authenticator.token else {
            return
        }
        Task {
            let info = await database.corporateDatabaseInformation(for: event, authToken: token)
            guard let info,
                  planner.activeEvent?.number == event.number,
                  !database.hasCorporateData,
                  !isReloadingData,
                  !authenticator.isOfflineModeActive,
                  !authenticator.isAuthenticating,
                  backupManager.restorablePID == nil else {
                return
            }
            pendingCorporateDownloadEvent = event
            pendingCorporateDownloadInfo = info
            unifier.hide()
            try? await Task.sleep(for: .seconds(0.5))
            isCorporateDownloadPromptShowing = true
        }
    }

    func startPendingCorporateDownload() {
        guard let event = pendingCorporateDownloadEvent else { return }
        let info = pendingCorporateDownloadInfo
        let token = authenticator.token ?? OpenIDToken()
        oasis.open {
            Task {
                UIApplication.shared.isIdleTimerDisabled = true
                await oasis.setHeaderText("Shared.LoadingHeader.Download")
                await oasis.setBodyText("Loading.DownloadCorporateDatabase")
                let didDownload = await database.refreshCorporateDatabase(
                    for: event,
                    authToken: token,
                    information: info,
                    isActiveEvent: planner.activeEvent?.number == event.number
                ) { progress in
                    await oasis.setProgress(progress)
                }
                UIApplication.shared.isIdleTimerDisabled = false
                oasis.close()
                if didDownload || database.hasCorporateData {
                    pendingCorporateDownloadEvent = nil
                    pendingCorporateDownloadInfo = nil
                    unifier.show()
                } else {
                    isCorporateDownloadFailedAlertShowing = true
                }
            }
        }
    }

    func dismissCorporateDownloadPrompt() {
        if let event = pendingCorporateDownloadEvent {
            markCorporatePromptDismissed(for: event.number)
        }
        pendingCorporateDownloadEvent = nil
        pendingCorporateDownloadInfo = nil
        unifier.show()
    }

}

extension View {
    func dataLifecycle() -> some View {
        self.modifier(DataLifecycleModifier())
    }
}
