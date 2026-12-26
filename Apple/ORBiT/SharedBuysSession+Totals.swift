import Foundation

@MainActor
public extension SharedBuysSession {

    public func adoptIdentity() {
        let storedPID = UserDefaults.standard.integer(forKey: "My.LastKnownPID")
        let storedNickname = UserDefaults.standard.string(forKey: "My.LastKnownNickname") ?? ""
        actorPID = storedPID != 0 ? storedPID : Self.localActorID()
        if !storedNickname.isEmpty { nickname = storedNickname }
        if nickname.isEmpty { nickname = String(localized: "Buys.Shared.You") }
    }

    /// Negative so it never collides with a circle.ms PID; 32-bit because Android decodes an `Int`.
    static func localActorID() -> Int {
        let key = "My.LocalActorID"
        let existing = UserDefaults.standard.integer(forKey: key)
        if existing != 0, Int32(exactly: existing) != nil { return existing }
        let minted = -Int(Int32.random(in: 1...Int32.max))
        UserDefaults.standard.set(minted, forKey: key)
        return minted
    }

    public var yourShare: Int {
        items.filter { $0.assignee == actorPID && $0.status != .cancelled }
            .reduce(0) { $0 + $1.cost }
    }

    public var groupTotal: Int {
        items.filter { $0.status != .cancelled }.reduce(0) { $0 + $1.cost }
    }

    public var hasUnsentChanges: Bool {
        if case .connected = status { return false }
        return bluetoothPeers == 0 && !changes.isEmpty
    }
}
