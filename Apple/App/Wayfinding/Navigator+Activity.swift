import AXiS
import Foundation
#if os(iOS) && !targetEnvironment(macCatalyst)
import ActivityKit
import ORBiT
import UIKit

extension Navigator {

    private var activityState: RouteAttributes.ContentState? {
        guard let route, let guidance = currentGuidance else { return nil }
        let currentStep = guidance.step
        let currentStop = guidance.stop
        return RouteAttributes.ContentState(
            instruction: guidance.instruction,
            symbolName: guidance.symbolName,
            stopSpace: currentStop.spaceName,
            stopName: currentStop.name,
            circleID: currentStop.circleID,
            progress: returnQueue.isReturning
                ? String(localized: "Route.Return.Progress.\(currentStep.stopIndex + 1).\(route.stops.count)")
                : String(localized: "Route.Stop.\(currentStep.stopIndex + 1).\(route.stops.count)"),
            stopNumber: currentStep.stopIndex + 1,
            stopCount: route.stops.count,
            isArriving: currentStep.isArrival,
            canReportBlocked: canReportBlocked
        )
    }

    func updateActivity(hallName: String? = nil) {
        guard let state = activityState else { return }
        let content = ActivityContent(state: state, staleDate: nil)
        if let current = activity as? Activity<RouteAttributes> {
            let id = current.id
            Task { await Self.update(id, with: state) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        for stray in Activity<RouteAttributes>.activities.map(\.id) {
            Task { await Self.finish(stray) }
        }
        let attributes = RouteAttributes(title: String(localized: "Route.Title"), hallName: hallName ?? "")
        activity = try? Activity.request(attributes: attributes, content: content, pushType: nil)
    }

    func endActivity() {
        guard let current = activity as? Activity<RouteAttributes> else { return }
        let id = current.id
        activity = nil
        RouteCutStore.removeAll()
        Task { await Self.finish(id) }
    }

    func storeActivityCuts(for stops: [RouteStop], database: Database) async {
        for stop in stops where !RouteCutStore.contains(stop.circleID) {
            guard !Task.isCancelled else { return }
            let image: UIImage?
            if stop.isCorporate {
                image = await database.corporateCutImageAsync(for: stop.circleID)
            } else {
                image = await database.circleImageAsync(for: stop.circleID)
            }
            guard let image, let data = SharedBuysActivityImageStore.thumbnail(of: image) else { continue }
            RouteCutStore.save(data, for: stop.circleID)
        }
    }

    nonisolated private static func update(_ id: String, with state: RouteAttributes.ContentState) async {
        guard let activity = Activity<RouteAttributes>.activities.first(where: { $0.id == id }) else { return }
        await activity.update(ActivityContent(state: state, staleDate: nil))
    }

    nonisolated private static func finish(_ id: String) async {
        guard let activity = Activity<RouteAttributes>.activities.first(where: { $0.id == id }) else { return }
        await activity.end(nil, dismissalPolicy: .immediate)
    }

    func connectActivityButtons(database: Database) {
        RouteIntentBridge.handler = { [weak self] isForward in
            if isForward {
                self?.skip(database: database)
            } else {
                self?.previous(database: database)
            }
        }
        RouteIntentBridge.visitedHandler = { [weak self] in
            self?.markVisitedAndContinue(database: database)
        }
        RouteIntentBridge.blockedHandler = { [weak self] in
            self?.reportBlocked(database: database)
        }
    }
}
#else
extension Navigator {
    func updateActivity(hallName: String? = nil) {}
    func endActivity() {}
    func storeActivityCuts(for stops: [RouteStop], database: Database) async {}
    func connectActivityButtons(database: Database) {}
}
#endif
