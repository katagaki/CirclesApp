#if os(iOS) && !targetEnvironment(macCatalyst)
import ActivityKit
import Foundation

@MainActor
public extension SharedBuysSession {

    public var activityState: SharedBuysAttributes.ContentState {
        let mine = items.filter { $0.assignee == actorPID }
        let pending = mine.filter { $0.status == .pending }
        let next = pending.first { $0.id == activityItemID } ?? pending.first
        let circle = next.flatMap { relayedCircles[$0.circleID] }
        return SharedBuysAttributes.ContentState(
            nextItemName: next?.name ?? String(localized: "Buys.Activity.AllDone"),
            nextItemDetail: next.map { "¥\($0.cost.formatted(.number))" } ?? "",
            circleName: circle?.name,
            circleSpace: circle?.space,
            boughtCount: mine.filter { $0.status == .bought }.count,
            assignedCount: mine.count,
            memberNames: members.values.sorted(),
            imageKey: next.flatMap(activityImageKey),
            canFlip: pending.count > 1
        )
    }

    /// Moves the activity to the next or previous item this member still has to buy,
    /// wrapping at either end.
    func flipActivity(forward: Bool) {
        let pending = items.filter { $0.assignee == actorPID && $0.status == .pending }
        guard pending.count > 1 else { return }
        let current = pending.firstIndex { $0.id == activityItemID } ?? 0
        let offset = forward ? 1 : pending.count - 1
        activityItemID = pending[(current + offset) % pending.count].id
        updateActivity()
    }

    func connectActivityButtons() {
        SharedBuysIntentBridge.flipHandler = { [weak self] isForward in
            self?.flipActivity(forward: isForward)
        }
    }

    private func activityImageKey(for item: SharedBuyItem) -> String? {
        let key = item.imageID ?? "pending-\(item.id)"
        guard let image = image(for: item),
              SharedBuysActivityImageStore.save(image, for: key) else { return nil }
        return key
    }

    public var activityCount: Int {
        Activity<SharedBuysAttributes>.activities.count
    }

    public var activitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    public var liveActivity: Activity<SharedBuysAttributes>? {
        activity as? Activity<SharedBuysAttributes>
    }

    /// Runs on every restore, since a stray from an earlier launch is unreachable otherwise.
    public func adoptActivity() {
        let strays = Activity<SharedBuysAttributes>.activities
            .filter { $0.attributes.roomID != roomID }
            .map(\.id)
        for stray in strays {
            note("stray live activity ended")
            Task { await Self.finish(stray) }
        }
        if activity == nil, let roomID,
           let existing = Activity<SharedBuysAttributes>.activities
            .first(where: { $0.attributes.roomID == roomID }) {
            activity = existing
            note("live activity adopted")
        }
        updateActivity()
    }

    /// Starts only once this member has an item.
    public func startActivity() {
        let state = activityState
        guard isActive, state.assignedCount > 0 else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            note("live activity not permitted")
            return
        }
        guard liveActivity == nil, let roomID else { return }
        do {
            activity = try Activity.request(
                attributes: SharedBuysAttributes(roomID: roomID),
                content: ActivityContent(state: state, staleDate: nil)
            )
            note("live activity started")
        } catch {
            note("live activity failed: \(error.localizedDescription)")
        }
    }

    /// An activity exists exactly while this member has something assigned.
    public func updateActivity() {
        let state = activityState
        guard isActive, state.assignedCount > 0 else {
            endActivity()
            return
        }
        guard let identifier = liveActivity?.id else {
            startActivity()
            return
        }
        Task { await Self.push(state, to: identifier) }
    }

    public func endActivity() {
        guard let identifier = liveActivity?.id else {
            activity = nil
            return
        }
        activity = nil
        SharedBuysActivityImageStore.removeAll()
        Task { await Self.finish(identifier) }
        note("live activity ended")
    }

    private nonisolated static func push(
        _ state: SharedBuysAttributes.ContentState,
        to identifier: String
    ) async {
        guard let live = Activity<SharedBuysAttributes>.activities
            .first(where: { $0.id == identifier }) else { return }
        await live.update(ActivityContent(state: state, staleDate: nil))
    }

    private nonisolated static func finish(_ identifier: String) async {
        guard let live = Activity<SharedBuysAttributes>.activities
            .first(where: { $0.id == identifier }) else { return }
        await live.end(nil, dismissalPolicy: .immediate)
    }
}
#else
import Foundation

/// Stubs, since Mac Catalyst has no usable ActivityKit.
@MainActor
public extension SharedBuysSession {
    var activityCount: Int { 0 }
    var activitiesEnabled: Bool { false }
    func adoptActivity() {}
    func connectActivityButtons() {}
    func startActivity() {}
    func updateActivity() {}
    func endActivity() {}
}
#endif
