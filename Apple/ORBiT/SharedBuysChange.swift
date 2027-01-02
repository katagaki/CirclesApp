import Foundation

public enum SharedBuyKind: Int, Codable, Sendable {
    case addItem = 0
    case setStatus = 1
    case setAssignee = 2
    case setCost = 3
    case removeItem = 4
    case memberJoined = 5
    case renameItem = 6

    /// Circle name and space, sent once per circle for members without the catalog.
    case circleInfo = 7

    /// This device's P-256 agreement key, which the room owner seals a new key to.
    case memberKey = 8

    /// A new room's key, sealed by the owner to one device, named by `itemID`.
    case rekey = 9

    /// The item's photo, as the relay's image ID in `text`. The bytes live in R2.
    case setImage = 10

    /// Bluetooth only carries small payloads, so only status flips travel over it.
    public var travelsOverBluetooth: Bool {
        switch self {
        case .setStatus: true
        default: false
        }
    }
}

public enum SharedBuyStatus: Int, Codable, Sendable {
    case pending = 0
    case bought = 1
    case cancelled = 2

    public var next: SharedBuyStatus {
        switch self {
        case .pending: .bought
        case .bought: .cancelled
        case .cancelled: .pending
        }
    }

    /// Mirrors Android's `SharedBuyStatus.next`, where anything unrecognised cycles to pending.
    public static func next(after rawStatus: Int) -> SharedBuyStatus {
        SharedBuyStatus(rawValue: rawStatus)?.next ?? .pending
    }
}

public struct SharedBuyPayload: Codable, Sendable {
    public var actor: Int

    /// Raw, so an unknown kind folds as a no-op instead of failing to decode.
    public var rawKind: Int

    public var itemID: String
    public var circleID: Int
    public var text: String?
    public var value: Int?

    /// Only `circleInfo` sets it. A separate field, since a circle name may contain any delimiter.
    public var space: String?

    /// Lamport clock that orders the fold. Absent on older changes, which order by `seq`.
    public var clock: Int?

    /// The author's Ed25519 public key, base64url. Only `memberJoined` carries it.
    ///
    /// A device's first `memberJoined` pins its key for the rest of the room: every later
    /// record from that device must carry a `signature` the key verifies, so a member
    /// holding the room key can no longer write as somebody else's device.
    public var publicKey: String?

    /// Ed25519 over `SharedBuysCrypto.signInput`, base64url. Absent from older builds,
    /// whose devices stay unsigned for the life of the room.
    public var signature: String?

    public var kind: SharedBuyKind? { SharedBuyKind(rawValue: rawKind) }

    public init(
        actor: Int,
        kind: SharedBuyKind,
        itemID: String,
        circleID: Int,
        text: String? = nil,
        value: Int? = nil,
        space: String? = nil,
        clock: Int? = nil,
        publicKey: String? = nil
    ) {
        self.actor = actor
        self.rawKind = kind.rawValue
        self.itemID = itemID
        self.circleID = circleID
        self.text = text
        self.value = value
        self.space = space
        self.clock = clock
        self.publicKey = publicKey
    }

    enum CodingKeys: String, CodingKey {
        case actor = "a"
        case rawKind = "k"
        case itemID = "i"
        case circleID = "c"
        case text = "t"
        case value = "v"
        case space = "s"
        case clock = "l"
        case publicKey = "p"
        case signature = "g"
    }
}

public struct SharedBuyChange: Codable, Sendable, Identifiable, Hashable {
    public var device: String
    public var seq: Int
    public var payload: SharedBuyPayload

    public var id: String { "\(device)#\(seq)" }

    /// Where the change sits in the fold.
    public var order: Int { payload.clock ?? seq }

    public static func == (lhs: SharedBuyChange, rhs: SharedBuyChange) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A circle as the shared log describes it, for a member who cannot look it up.
public struct SharedBuyCircle: Identifiable, Sendable, Hashable {
    public let id: Int
    public let name: String
    public let space: String?
}

public struct SharedBuyItem: Identifiable, Sendable, Hashable {
    public let id: String
    public let circleID: Int
    public var name: String
    public var cost: Int

    /// The status exactly as the log recorded it, which may not be one of the three
    /// this build knows. Kept raw so a status flip written by a newer build survives a
    /// round trip through this one, and so cycling matches Android.
    public var rawStatus: Int

    public var assignee: Int?
    public var isRemoved: Bool
    public var lastTouchedBy: Int
    public var imageID: String?

    public var status: SharedBuyStatus { SharedBuyStatus(rawValue: rawStatus) ?? .pending }
}

public enum SharedBuyFold {
    public static func items(from changes: [SharedBuyChange]) -> [SharedBuyItem] {
        var byID: [String: SharedBuyItem] = [:]
        var order: [String] = []
        var deferred: [String: [SharedBuyChange]] = [:]

        for change in changes.sorted(by: ordered) {
            let payload = change.payload
            // A kind this build does not understand cannot be folded into an item, but
            // it stays in `changes` and in the version vector so the log still matches
            // a build that does understand it.
            guard let kind = payload.kind else { continue }
            switch kind {
            case .addItem:
                if byID[payload.itemID] == nil { order.append(payload.itemID) }
                byID[payload.itemID] = SharedBuyItem(
                    id: payload.itemID,
                    circleID: payload.circleID,
                    name: payload.text ?? "",
                    cost: payload.value ?? 0,
                    rawStatus: SharedBuyStatus.pending.rawValue,
                    assignee: nil,
                    isRemoved: false,
                    lastTouchedBy: payload.actor,
                    imageID: nil
                )
                // A mutation can land before the addItem it targets: Bluetooth carries
                // status flips but never the item itself, so a peer can learn that
                // something was bought before the relay delivers what it is. Replay
                // whatever was parked on this item, in the same order it was folded.
                for pending in deferred.removeValue(forKey: payload.itemID) ?? [] {
                    apply(pending, to: &byID)
                }
            case .memberJoined, .circleInfo, .memberKey, .rekey:
                continue
            default:
                if byID[payload.itemID] == nil {
                    deferred[payload.itemID, default: []].append(change)
                } else {
                    apply(change, to: &byID)
                }
            }
        }
        return order.compactMap { byID[$0] }.filter { !$0.isRemoved }
    }

    private static func apply(_ change: SharedBuyChange, to byID: inout [String: SharedBuyItem]) {
        let payload = change.payload
        guard let kind = payload.kind else { return }
        switch kind {
        case .setStatus:
            // Stored raw. Coercing an unrecognised status to pending here made this
            // device disagree with Android, which keeps the value it was sent.
            byID[payload.itemID]?.rawStatus = payload.value ?? 0
            byID[payload.itemID]?.lastTouchedBy = payload.actor
        case .setAssignee:
            byID[payload.itemID]?.assignee = payload.value
            byID[payload.itemID]?.lastTouchedBy = payload.actor
        case .setCost:
            byID[payload.itemID]?.cost = payload.value ?? 0
            byID[payload.itemID]?.lastTouchedBy = payload.actor
        case .renameItem:
            byID[payload.itemID]?.name = payload.text ?? ""
            byID[payload.itemID]?.lastTouchedBy = payload.actor
        case .removeItem:
            byID[payload.itemID]?.isRemoved = true
        case .setImage:
            byID[payload.itemID]?.imageID = payload.text
        case .addItem, .memberJoined, .circleInfo, .memberKey, .rekey:
            break
        }
    }

    /// Circle name and space per circle ID, as the log carries them.
    ///
    /// Only ever a fallback for a member holding the catalog database, which is both
    /// richer and current; for a guest it is the only source there is.
    public static func circles(from changes: [SharedBuyChange]) -> [Int: SharedBuyCircle] {
        var result: [Int: SharedBuyCircle] = [:]
        for change in changes.sorted(by: ordered) where change.payload.kind == .circleInfo {
            result[change.payload.circleID] = SharedBuyCircle(
                id: change.payload.circleID,
                name: change.payload.text ?? "",
                space: change.payload.space
            )
        }
        return result
    }

    /// The agreement key each device last announced, as base64url text.
    static func memberKeys(from changes: [SharedBuyChange]) -> [String: String] {
        var result: [String: String] = [:]
        for change in changes.sorted(by: { $0.seq < $1.seq }) where change.payload.kind == .memberKey {
            result[change.device] = change.payload.text
        }
        return result
    }

    /// The member each device first joined as.
    static func deviceActors(from changes: [SharedBuyChange]) -> [String: Int] {
        var result: [String: Int] = [:]
        for change in changes.sorted(by: { $0.seq < $1.seq })
        where change.payload.kind == .memberJoined && result[change.device] == nil {
            result[change.device] = change.payload.actor
        }
        return result
    }

    public static func members(from changes: [SharedBuyChange]) -> [Int: String] {
        var result: [Int: String] = [:]
        for change in changes.sorted(by: ordered) where change.payload.kind == .memberJoined {
            result[change.payload.actor] = change.payload.text ?? ""
        }
        return result
    }

    private static func ordered(_ lhs: SharedBuyChange, _ rhs: SharedBuyChange) -> Bool {
        lhs.order == rhs.order ? lhs.device < rhs.device : lhs.order < rhs.order
    }
}
