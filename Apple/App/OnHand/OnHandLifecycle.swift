import SwiftData
import SwiftUI
import AXiS
import RADiUS

struct OnHandLifecycle: ViewModifier {

    @Environment(\.modelContext) var modelContext
    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Favorites.self) var favorites
    @Environment(Database.self) var database
    @Environment(Events.self) var events
    @Environment(Navigator.self) var navigator

    @State var isSyncing: Bool = false
    @State var needsResync: Bool = false
    @State var lastBuiltPayload: OnHandPayload?

    private var guideSyncTrigger: String {
        let stepCount = navigator.route?.steps.count ?? 0
        let guidance = navigator.currentGuidance
        let state = "\(navigator.isActive)-\(navigator.isPlanning)-\(navigator.isTrapped)-\(navigator.isFinished)"
        let stopID = guidance?.stop.circleID ?? 0
        let progress = "\(navigator.stepIndex)-\(stepCount)-\(stopID)"
        return "\(state)-\(navigator.canCircleBack)-\(progress)-\(guidance?.instruction ?? "")"
    }

    func body(content: Content) -> some View {
        content
            .task(priority: .utility) {
                OnHandSync.shared.onIntentReceived = { intent in
                    Task { await apply(intent) }
                }
                let isReachable = await Task.detached(priority: .utility) {
                    OnHandSync.shared.activate()
                    return OnHandSync.shared.isWatchReachable
                }.value
                if isReachable {
                    await pushPayload()
                }
            }
            .onChange(of: favorites.items?.count) {
                Task { await pushPayload() }
            }
            .onChange(of: favorites.invalidationID) {
                Task { await pushPayload() }
            }
            .onChange(of: events.activeEventNumber) {
                Task { await pushPayload() }
            }
            .onChange(of: authenticator.isUsingWithoutAccount) {
                Task { await pushPayload() }
            }
            .onChange(of: customEvents.loadedRevision) {
                if authenticator.isUsingWithoutAccount {
                    Task { await pushPayload() }
                }
            }
            .onChange(of: guideSyncTrigger) {
                Task { await pushGuideUpdate() }
            }
            .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave, object: modelContext)) { _ in
                guard navigator.currentStep?.isArrival == true, OnHandSync.shared.isWatchReachable,
                      lastBuiltPayload?.guide?.isVisited != navigator.currentStopIsVisited else { return }
                Task { await pushGuideUpdate() }
            }
    }

    func pushPayload() async {
        #if DEBUG
        debugPrint("OnHand: push requested, \(OnHandSync.shared.stateDescription)")
        #endif
        guard OnHandSync.shared.isWatchReachable else { return }
        if isSyncing {
            needsResync = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }

        repeat {
            needsResync = false
            await withBackgroundAssertion { await buildAndSendPayload() }
        } while needsResync && !Task.isCancelled
    }

    func pushGuideUpdate() async {
        guard OnHandSync.shared.isWatchReachable else { return }
        let customEvent = authenticator.isUsingWithoutAccount ? customEvents.activeEvent : nil
        let eventNumber = customEvent?.eventNumber ?? events.activeEventNumber
        guard eventNumber > 0 else { return }

        let guide = await OnHandPayloadBuilder.buildGuide(
            navigator: navigator,
            database: database,
            customEvent: customEvent,
            eventNumber: eventNumber
        )

        OnHandSync.shared.sendGuide(guide)

        if var payload = lastBuiltPayload, payload.eventNumber == eventNumber {
            payload.guide = guide
            payload.generatedAt = .now
            lastBuiltPayload = payload
            OnHandSync.shared.send(payload)
            if guide != nil {
                await pushAssets(for: payload)
            }
        } else {
            await pushPayload()
        }
    }

    func withBackgroundAssertion(_ operation: @escaping @MainActor () async -> Void) async {
        let work = Task { @MainActor in await operation() }
        let identifier = UIApplication.shared.beginBackgroundTask(withName: "OnHandSync") {
            work.cancel()
        }
        await work.value
        if identifier != .invalid {
            UIApplication.shared.endBackgroundTask(identifier)
        }
    }

    func buildAndSendPayload() async {
        let isAccountless = authenticator.isUsingWithoutAccount
        let customEvent = isAccountless ? customEvents.activeEvent : nil
        if isAccountless && customEvent == nil {
            let empty = OnHandPayload(
                eventNumber: 0,
                eventName: "",
                generatedAt: .now,
                days: [],
                favorites: [],
                guide: nil
            )
            lastBuiltPayload = empty
            OnHandSync.shared.send(empty)
            OnHandSync.shared.sendGuide(nil)
            return
        }
        let (items, mapped) = await favoriteItems(isCustomEvent: isAccountless)
        let payload = await OnHandPayloadBuilder.build(
            favoriteItems: items,
            wcIDMappedItems: mapped,
            database: database,
            events: events,
            customEvent: customEvent,
            navigator: navigator,
            visitedCircleIDs: visitedCircleIDs(eventNumber: customEvent?.eventNumber ?? events.activeEventNumber)
        )
        guard let payload else {
            #if DEBUG
            debugPrint("OnHand: no payload built (favorites: \(items.count), event: \(events.activeEventNumber))")
            #endif
            return
        }
        #if DEBUG
        debugPrint("OnHand: sending \(payload.favorites.count) favorites for event \(payload.eventNumber)")
        #endif
        lastBuiltPayload = payload
        OnHandSync.shared.send(payload)
        OnHandSync.shared.sendGuide(payload.guide)
        await pushAssets(for: payload)
    }

    func pushAssets(for payload: OnHandPayload) async {
        let revision = authenticator.isUsingWithoutAccount ? customEvents.loadedRevision : 0
        let version = OnHandAssetBuilder.version(
            for: payload,
            navigator: navigator,
            customEventRevision: revision
        )
        guard !OnHandSync.shared.hasSentAssets(version: version) else { return }
        guard let bundle = await OnHandAssetBuilder.build(
            payload: payload,
            navigator: navigator,
            database: database,
            customEventRevision: revision
        ) else { return }
        #if DEBUG
        debugPrint("OnHand: sending \(bundle.circleCuts.count) cuts, \(bundle.maps.count) hall maps")
        #endif
        OnHandSync.shared.send(bundle)
    }

    func favoriteItems(isCustomEvent: Bool) async -> (
        [UserFavorites.Response.FavoriteItem],
        [Int: UserFavorites.Response.FavoriteItem]
    ) {
        if isCustomEvent {
            return (favorites.items ?? [], favorites.wcIDMappedItems ?? [:])
        }
        if let items = favorites.items, !items.isEmpty {
            return (items, favorites.wcIDMappedItems ?? [:])
        }
        let actor = FavoritesActor(modelContainer: sharedModelContainer)
        return await actor.cached()
    }

    func visitedCircleIDs(eventNumber: Int) -> Set<Int> {
        let descriptor = FetchDescriptor<CirclesVisitEntry>(
            predicate: #Predicate { $0.eventNumber == eventNumber }
        )
        guard let entries = try? modelContext.fetch(descriptor) else { return [] }
        return Set(entries.map { $0.circleID })
    }

    func apply(_ intent: OnHandIntent) async {
        let eventNumber = (authenticator.isUsingWithoutAccount ? customEvents.activeEvent?.eventNumber : nil)
            ?? events.activeEventNumber
        switch intent.kind {
        case .toggleVisited:
            let actor = VisitActor(modelContainer: sharedModelContainer)
            await actor.toggleVisit(circleID: intent.circleID, eventNumber: eventNumber)
            await pushPayload()
        case .cycleBuyItem:
            guard let itemID = intent.itemID else { return }
            guard let entry = BuysDatabase.shared.entry(for: intent.circleID, eventNumber: eventNumber),
                  var item = entry.items.first(where: { $0.id == itemID }) else { return }
            item.status = item.status.next
            BuysDatabase.shared.updateItem(item, eventNumber: eventNumber)
            await pushPayload()
        case .guideNext, .guideSkip:
            navigator.next(database: database, confirmingSkip: intent.kind == .guideSkip ? intent.circleID : nil)
        case .guideCircleBack:
            navigator.circleBack(database: database)
        case .guidePrevious:
            navigator.previous(database: database)
        case .guideMarkVisited:
            navigator.markVisitedAndContinue(database: database)
            await pushPayload()
        case .guideReportBlocked:
            navigator.reportBlocked(database: database)
        case .guideEnd:
            navigator.end()
        }
    }
}

extension View {
    func onHandLifecycle() -> some View {
        modifier(OnHandLifecycle())
    }
}
