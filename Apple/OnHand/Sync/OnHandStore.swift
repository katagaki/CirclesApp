import Foundation
import Observation
import SwiftUI
import WatchConnectivity

@Observable
@MainActor
final class OnHandStore {

    var payload: OnHandPayload = .empty
    var hasReceivedPayload: Bool = false
    var assetsVersion: Int = 0
    var isShowingFavoritesDuringGuide: Bool = false

    var colorFilter: Int = UserDefaults.standard.object(forKey: "OnHand.ColorFilter") as? Int ?? -1 {
        didSet { UserDefaults.standard.set(colorFilter, forKey: "OnHand.ColorFilter") }
    }

    @ObservationIgnored private let connection = OnHandConnection()

    init() {
        payload = OnHandPayloadCache.load() ?? .empty
        hasReceivedPayload = payload.generatedAt != .distantPast
    }

    func activate() {
        connection.onPayloadReceived = { [weak self] payload in
            guard let self else { return }
            let hadGuide = self.payload.guide != nil
            self.payload = payload
            self.hasReceivedPayload = true
            if payload.guide == nil || !hadGuide {
                self.isShowingFavoritesDuringGuide = false
            }
            OnHandPayloadCache.save(payload)
        }
        connection.onGuideReceived = { [weak self] guide in
            guard let self else { return }
            let hadGuide = self.payload.guide != nil
            self.payload.guide = guide
            if guide == nil || !hadGuide {
                self.isShowingFavoritesDuringGuide = false
            }
            OnHandPayloadCache.save(self.payload)
        }
        connection.onAssetsReceived = { [weak self] in
            guard let self else { return }
            self.assetsVersion += 1
        }
        connection.activate()
    }

    var availableColors: [OnHandColor] {
        if payload.favorites.contains(where: { $0.colorValue == OnHandColor.uncolored.rawValue }) {
            return [.uncolored] + OnHandColor.assignable
        }
        return OnHandColor.assignable
    }

    // MARK: Reading

    func favorites(on day: Int) -> [OnHandFavorite] {
        payload.favorites
            .filter { $0.day == day && matchesColorFilter($0) }
            .sorted { $0.spaceLabel < $1.spaceLabel }
    }

    func matchesColorFilter(_ favorite: OnHandFavorite) -> Bool {
        colorFilter < 0 || favorite.colorValue == colorFilter
    }

    func day(id: Int) -> OnHandDay? {
        payload.days.first { $0.id == id }
    }

    func nextStop(on day: Int) -> (favorite: OnHandFavorite, position: Int, total: Int)? {
        let route = favorites(on: day)
        guard !route.isEmpty else { return nil }
        let index = route.firstIndex { !$0.isVisited } ?? 0
        return (route[index], index + 1, route.count)
    }

    func remainingCost(on day: Int) -> Int {
        favorites(on: day)
            .flatMap { $0.items }
            .filter { $0.statusValue == 0 }
            .reduce(0) { $0 + $1.cost }
    }

    // MARK: Writing

    func toggleVisited(_ circleID: Int) {
        guard let index = payload.favorites.firstIndex(where: { $0.id == circleID }) else { return }
        payload.favorites[index].isVisited.toggle()
        OnHandPayloadCache.save(payload)
        connection.send(OnHandIntent(kind: .toggleVisited, circleID: circleID, itemID: nil))
    }

    func cycleBuyItem(circleID: Int, itemID: String) {
        var didUpdate = false
        if let favoriteIndex = payload.favorites.firstIndex(where: { $0.id == circleID }),
           let itemIndex = payload.favorites[favoriteIndex].items.firstIndex(where: { $0.id == itemID }) {
            let current = payload.favorites[favoriteIndex].items[itemIndex].statusValue
            payload.favorites[favoriteIndex].items[itemIndex].statusValue = (current + 1) % 3
            didUpdate = true
        }
        if var guide = payload.guide,
           guide.buysEntryID == circleID,
           let itemIndex = guide.items.firstIndex(where: { $0.id == itemID }) {
            let current = guide.items[itemIndex].statusValue
            guide.items[itemIndex].statusValue = (current + 1) % 3
            payload.guide = guide
            didUpdate = true
        }
        guard didUpdate else { return }
        OnHandPayloadCache.save(payload)
        connection.send(OnHandIntent(kind: .cycleBuyItem, circleID: circleID, itemID: itemID))
    }

    // MARK: Guide

    func guideNext() {
        connection.send(OnHandIntent(kind: .guideNext, circleID: 0, itemID: nil))
    }

    func guidePrevious() {
        connection.send(OnHandIntent(kind: .guidePrevious, circleID: 0, itemID: nil))
    }

    func guideMarkVisited() {
        if let guide = payload.guide,
           !guide.isCorporate,
           let index = payload.favorites.firstIndex(where: { $0.id == guide.circleID }) {
            payload.favorites[index].isVisited = true
            OnHandPayloadCache.save(payload)
        }
        connection.send(OnHandIntent(kind: .guideMarkVisited, circleID: payload.guide?.circleID ?? 0, itemID: nil))
    }

    func guideReportBlocked() {
        connection.send(OnHandIntent(kind: .guideReportBlocked, circleID: 0, itemID: nil))
    }

    func guideEnd() {
        payload.guide = nil
        isShowingFavoritesDuringGuide = false
        OnHandPayloadCache.save(payload)
        connection.send(OnHandIntent(kind: .guideEnd, circleID: 0, itemID: nil))
    }
}

enum OnHandPayloadCache {

    private static var fileURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appending(path: "OnHandPayload.json")
    }

    static func load() -> OnHandPayload? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(OnHandPayload.self, from: data)
    }

    static func save(_ payload: OnHandPayload) {
        guard let fileURL, let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

final class OnHandConnection: NSObject, WCSessionDelegate, @unchecked Sendable {

    @MainActor var onPayloadReceived: ((OnHandPayload) -> Void)?
    @MainActor var onGuideReceived: ((OnHandGuide?) -> Void)?
    @MainActor var onAssetsReceived: (() -> Void)?

    private var activeSession: WCSession? {
        WCSession.isSupported() ? WCSession.default : nil
    }

    func activate() {
        guard let activeSession else { return }
        activeSession.delegate = self
        if activeSession.activationState != .activated {
            activeSession.activate()
        }
        deliver(activeSession.receivedApplicationContext)
    }

    func send(_ intent: OnHandIntent) {
        guard let activeSession, activeSession.activationState == .activated else { return }
        guard let data = try? JSONEncoder().encode(intent) else { return }
        let contents: [String: Any] = [OnHandMessage.intent: data]
        if activeSession.isReachable {
            activeSession.sendMessage(contents, replyHandler: nil) { _ in
                activeSession.transferUserInfo(contents)
            }
        } else {
            activeSession.transferUserInfo(contents)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: (any Error)?
    ) {
        deliver(session.receivedApplicationContext)
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        deliver(context)
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let data = message[OnHandMessage.guide] as? Data,
           let update = try? JSONDecoder().decode(OnHandGuideUpdate.self, from: data) {
            Task { @MainActor in
                self.onGuideReceived?(update.guide)
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard let data = try? Data(contentsOf: file.fileURL),
              let bundle = OnHandAssetBundle.decode(from: data) else {
            return
        }
        OnHandAssets.unpack(bundle)
        Task { @MainActor in
            self.onAssetsReceived?()
        }
    }

    private nonisolated func deliver(_ context: [String: Any]) {
        guard let data = context[OnHandMessage.payload] as? Data,
              let payload = try? JSONDecoder().decode(OnHandPayload.self, from: data) else {
            return
        }
        Task { @MainActor in
            self.onPayloadReceived?(payload)
        }
    }
}
