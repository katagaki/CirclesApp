import CryptoKit
import Foundation
import Observation

public enum SharedBuysStatus: Equatable {
    case idle
    case connecting
    case connected
    case offline(String)
}

@Observable
@MainActor
public final class SharedBuysSession {

    public init() {}

    public static let joinHost = "buys-join"

    /// The relay refuses a frame carrying more than this (`MAX_RECORDS_PER_FRAME`).
    public static let recordsPerFrame = SharedBuysRelay.maxRecordsPerFrame

    /// `addItem` emits two changes, and the relay allows 20 messages per 10 seconds.
    public static let coalesceWindow: Duration = .milliseconds(250)

    public var status: SharedBuysStatus = .idle
    public var log: [String] = []
    /// The compiled value is the development relay; `applyRelayConfig` settles the real one.
    public var relayBaseURL: String = "ws://127.0.0.1:8787" {
        didSet { if relayBaseURL != oldValue { isRelayConfigured = true } }
    }

    /// Whether Shared Buys is switched on for this build.
    ///
    /// Assumed on until the configuration says otherwise: a fetch that fails must leave a
    /// room already in progress working, so only an explicit `featureEnabled` of 0 takes
    /// the feature away.
    public internal(set) var isFeatureEnabled: Bool = true

    /// Whether the relay address has been settled, one way or another.
    public internal(set) var isRelayConfigured: Bool = false
    public var actorPID: Int = 0
    public var nickname: String = ""

    /// Unused, but open branches still assign it.
    public var isGuest: Bool = false

    @ObservationIgnored internal var isConnectDeferred: Bool = false

    public private(set) var sessionKey: Data?
    public private(set) var deviceID: String = ""
    @ObservationIgnored private var storedDeviceAuthKey: Data?
    var deviceAuthKey: Data {
        get {
            if let existing = storedDeviceAuthKey { return existing }
            let created = SharedBuysCrypto.newDeviceAuthKey()
            storedDeviceAuthKey = created
            return created
        }
        set { storedDeviceAuthKey = newValue }
    }
    @ObservationIgnored private var storedSigningKey: Data?
    var signingKey: Data {
        get {
            if let existing = storedSigningKey { return existing }
            let created = SharedBuysCrypto.newSigningKey()
            storedSigningKey = created
            return created
        }
        set { storedSigningKey = newValue }
    }
    @ObservationIgnored private var storedAgreementKey: Data?
    var agreementKey: Data {
        get {
            if let existing = storedAgreementKey { return existing }
            let created = SharedBuysCrypto.newAgreementKey()
            storedAgreementKey = created
            return created
        }
        set { storedAgreementKey = newValue }
    }
    /// The device that started the room, from the join link's `o`. Only it can re-key us.
    public private(set) var ownerDevice: String?
    var pushToken: String?
    var pushEnvironment: String = "sandbox"
    public private(set) var eventNumber: Int = 0
    public internal(set) var changes: [SharedBuyChange] = [] {
        didSet {
            foldCache = nil
            if changes.isEmpty { sealed = [:] }
        }
    }

    @ObservationIgnored private var foldCache: (
        items: [SharedBuyItem],
        members: [Int: String],
        circles: [Int: SharedBuyCircle]
    )?
    var lastSeq: Int = 0
    var clock: Int = 0
    fileprivate var reconnectAttempt: Int = 0
    fileprivate var reconnectTask: Task<Void, Never>?
    var outbox: [RelayRecord] = []
    var flushTask: Task<Void, Never>?
    private var relayTask: Task<Void, Never>?
    @ObservationIgnored var pendingWrite: SharedBuysStore.Pending?
    @ObservationIgnored var writeTask: Task<Void, Never>?
    #if SHARED_BUYS_BLUETOOTH
    /// Links we have already sent a want down, so each asks at most once.
    @ObservationIgnored var wantedPeers: Set<BluetoothPeer> = []
    #endif
    /// Each change sealed once, rather than on every want reply and every reconnect.
    @ObservationIgnored var sealed: [String: RelayRecord] = [:]
    @ObservationIgnored var keyCache: (sessionKey: Data, keys: SharedBuysKeys)?
    /// The batch being opened. Each waits for the one before, so a device's
    /// `memberJoined` is adopted before the records it signs are checked.
    @ObservationIgnored var ingestTask: Task<Void, Never>?
    public var activity: Any?
    let relay = SharedBuysRelay()
    #if SHARED_BUYS_BLUETOOTH
    let bluetooth = SharedBuysBluetooth()
    #endif

    /// Items whose photo is on its way up, or failed to get there.
    public internal(set) var imageSends: [String: SharedBuyImageSend] = [:]
    /// Moves when a photo lands in the cache, so rows showing a placeholder redraw.
    public internal(set) var imageRevision: Int = 0 {
        didSet { updateActivity() }
    }
    @ObservationIgnored var imageFetches: Set<String> = []
    @ObservationIgnored var unavailableImages: Set<String> = []
    @ObservationIgnored var activityItemID: String?
    @ObservationIgnored var carriedImages: [(image: Data, itemID: String, circleID: Int)] = []
    /// Set while the log is rewritten for a new room, which goes up whole on connect.
    @ObservationIgnored private var isRekeying: Bool = false

    public var isOwner: Bool { ownerDevice != nil && ownerDevice == deviceID }
    public var canRemoveMembers: Bool { isOwner && status == .connected }

    public var bluetoothPeers: Int = 0
    public var bluetoothNote: String = ""
    public var isBluetoothEnabled: Bool = true

    public var items: [SharedBuyItem] { fold().items }

    public var members: [Int: String] { fold().members }

    /// Circle name and space as the log carries them, for a member with no catalog.
    public var relayedCircles: [Int: SharedBuyCircle] { fold().circles }

    private func fold() -> (
        items: [SharedBuyItem],
        members: [Int: String],
        circles: [Int: SharedBuyCircle]
    ) {
        // Read first: the cache is not observed, so a view served from it would otherwise
        // never subscribe to the log and stop updating when records arrive.
        _ = changes
        if let foldCache { return foldCache }
        let folded = (
            items: SharedBuyFold.items(from: changes),
            members: SharedBuyFold.members(from: changes),
            circles: SharedBuyFold.circles(from: changes)
        )
        foldCache = folded
        return folded
    }

    public var joinURL: URL? {
        guard let sessionKey else { return nil }
        var components = URLComponents()
        components.scheme = "circles-app"
        components.host = Self.joinHost
        components.queryItems = [
            URLQueryItem(name: "v", value: "1"),
            URLQueryItem(name: "e", value: String(eventNumber)),
            URLQueryItem(name: "k", value: sessionKey.base64URL)
        ]
        if let ownerDevice {
            components.queryItems?.append(URLQueryItem(name: "o", value: ownerDevice))
        }
        return components.url
    }

    /// Gapless prefix only, or the relay withholds the gap.
    public var versionVector: [String: Int] {
        Self.contiguousPrefix(of: changes)
    }

    /// The highest `n` for which every sequence number from 1 to `n` is present. A
    /// device we hold nothing contiguous for is left out rather than claimed at 0.
    static func contiguousPrefix(of changes: [SharedBuyChange]) -> [String: Int] {
        var held: [String: Set<Int>] = [:]
        for change in changes { held[change.device, default: []].insert(change.seq) }
        return held.compactMapValues { seqs in
            var next = 1
            while seqs.contains(next) { next += 1 }
            return next > 1 ? next - 1 : nil
        }
    }

    public func restoreAsync() {
        adoptIdentity()
        Task.detached(priority: .utility) { [weak self] in
            let snapshot = SharedBuysStore.load()
            await MainActor.run {
                guard let self else { return }
                guard let snapshot, !self.isActive else {
                    self.adoptActivity()
                    return
                }
                self.applyRestoredSnapshot(snapshot)
            }
        }
    }

    private func applyRestoredSnapshot(_ snapshot: SharedBuysSnapshot) {
        sessionKey = snapshot.sessionKey
        deviceID = snapshot.deviceID
        deviceAuthKey = snapshot.deviceAuthKey ?? SharedBuysCrypto.newDeviceAuthKey()
        signingKey = snapshot.signingKey ?? SharedBuysCrypto.newSigningKey()
        agreementKey = snapshot.agreementKey ?? SharedBuysCrypto.newAgreementKey()
        ownerDevice = snapshot.ownerDevice
        eventNumber = snapshot.eventNumber
        lastSeq = snapshot.lastSeq
        changes = snapshot.changes
        clock = snapshot.clock ?? changes.map(\.order).max() ?? 0
        if SharedBuyFold.memberKeys(from: changes)[deviceID] != agreementPublicKeyText {
            announceAgreementKey()
        }
        note("restored room \(roomID ?? "?") as \(deviceID)")
        restoreUnsentImages()
        fetchMissingImages()
        adoptActivity()
        connect()
        startBluetooth()
    }

    public func start(eventNumber: Int, nickname: String) {
        // Starting a second room is leaving the first, exactly as joining one is: the
        // relay connection, the Bluetooth advertiser and the Live Activity all belong to
        // the room being replaced, and only `leave()` can still reach them.
        if isActive { leave() }
        let device = SharedBuysCrypto.newOwnerDeviceID()
        enter(
            SharedBuysCrypto.newSessionKey(),
            device: device,
            owner: device,
            eventNumber: eventNumber,
            nickname: nickname
        )
        note("started room \(roomID ?? "?") as \(deviceID)")
        connect()
        startBluetooth()
    }

    public func join(url: URL, nickname: String) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let raw = components.queryItems?.first(where: { $0.name == "k" })?.value,
              let key = Data(base64URL: raw), key.count == 32 else {
            note("bad join link")
            return
        }
        if key == sessionKey {
            if status != .connected, status != .connecting { connect() }
            return
        }
        let event = Int(components.queryItems?.first(where: { $0.name == "e" })?.value ?? "") ?? 0
        // Leaving first ends the old room's Live Activity, which `startActivity()` would keep.
        if isActive { leave() }
        let owner = components.queryItems?.first(where: { $0.name == "o" })?.value
        enter(key, owner: owner.flatMap { Data(hex: $0) == nil ? nil : $0 }, eventNumber: event, nickname: nickname)
        note("joined room \(roomID ?? "?") as \(deviceID)")
        connect()
        startBluetooth()
    }

    public func leave() {
        endActivity()
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempt = 0
        flushTask?.cancel()
        flushTask = nil
        outbox = []
        stopBluetooth()
        serializeRelay { [relay] in await relay.disconnect() }
        imageSends = [:]
        SharedBuysUnsentImages.clear()
        carriedImages = []
        sessionKey = nil
        deviceAuthKey = SharedBuysCrypto.newDeviceAuthKey()
        signingKey = SharedBuysCrypto.newSigningKey()
        agreementKey = SharedBuysCrypto.newAgreementKey()
        ownerDevice = nil
        changes = []
        lastSeq = 0
        clock = 0
        status = .idle
        submit(.clear)
        note("left session")
    }

    /// Runs relay lifecycle work in the order it was issued.
    ///
    /// `connect()` and `disconnect()` are called from synchronous main-actor code, so
    /// each reached the actor as its own unstructured task and the two could land in
    /// either order. Leaving a room and entering another in the same turn — `start()`,
    /// `join()` — could therefore hand the new room's socket to the old room's
    /// disconnect, leaving the session `.connecting` against a task that is already nil.
    /// Chaining each call onto the previous one is the await the call sites cannot do
    /// themselves without becoming async all the way up into the views.
    internal func serializeRelay(_ work: @escaping @Sendable () async -> Void) {
        let previous = relayTask
        relayTask = Task {
            await previous?.value
            await work()
        }
    }

    public func connect() {
        guard isFeatureEnabled else { return }
        guard let sessionKey, let roomID else { return }
        // A connect issued before the address is settled would dial the compiled
        // development default. Hold it, and let `applyRelayConfig` issue it.
        guard isRelayConfigured else {
            isConnectDeferred = true
            return
        }
        reconnectTask?.cancel()
        reconnectTask = nil
        status = .connecting
        let base = relayBaseURL
        let device = deviceID
        let deviceAuthKey = deviceAuthKey
        let vector = versionVector
        let pushToken = pushToken
        let pushEnvironment = pushEnvironment
        serializeRelay { [relay, weak self] in
            await relay.connect(
                SharedBuysRelay.Endpoint(
                    baseURL: base,
                    roomID: roomID,
                    deviceID: device,
                    deviceAuthKey: deviceAuthKey,
                    sessionKey: sessionKey,
                    vector: vector,
                    pushToken: pushToken,
                    pushEnvironment: pushEnvironment
                )
            ) { event in
                Task { @MainActor in self?.handle(event) }
            }
        }
    }

    @discardableResult
    fileprivate func append(
        _ kind: SharedBuyKind,
        itemID: String,
        circleID: Int,
        text: String? = nil,
        value: Int? = nil,
        space: String? = nil,
        actor: Int? = nil
    ) -> SharedBuyChange? {
        guard let sessionKey, let roomID else { return nil }
        lastSeq += 1
        clock += 1
        var payload = SharedBuyPayload(
            actor: actor ?? actorPID,
            kind: kind,
            itemID: itemID,
            circleID: circleID,
            text: text,
            value: value,
            space: space,
            clock: clock,
            publicKey: kind == .memberJoined
                ? SharedBuysCrypto.publicKey(signingKey: signingKey)?.base64URL
                : nil
        )
        payload.signature = SharedBuysCrypto.sign(
            SharedBuysCrypto.signInput(roomID: roomID, deviceID: deviceID, seq: lastSeq, payload: payload),
            signingKey: signingKey
        )?.base64URL
        let change = SharedBuyChange(device: deviceID, seq: lastSeq, payload: payload)
        changes.append(change)
        persist()
        guard !isRekeying, let record = seal(change, sessionKey: sessionKey, roomID: roomID) else { return change }
        enqueue(record)
        shareOverBluetooth(change)
        updateActivity()
        return change
    }

    private func handle(_ event: RelayEvent) {
        switch event {
        case .connected:
            status = .connected
            reconnectAttempt = 0
            note("connected")
            fetchMissingImages()
        case .held(let seq):
            // Our own history coming back from the relay means a save was lost; never
            // reuse a sequence number it already holds. `held` carries no tag, so it is
            // capped at what a room can hold: a relay that lies cannot push `lastSeq` out
            // of reach and strand every later write on this device.
            let held = min(max(seq, 0), Self.maxStoredRecords)
            lastSeq = max(lastSeq, held)
            resend(above: held)
        case .records(let records):
            ingest(records)
        case .failed(let reason):
            status = .offline(reason)
            note("failed: \(reason)")
            if reason != Self.storageFullSlug, reason != SharedBuysRelay.unattestedSlug {
                scheduleReconnect()
            }
        case .closed(let code):
            status = .offline("closed \(code)")
            note("closed \(code)")
            if code != Self.storageFullCode { scheduleReconnect() }
        }
    }

    /// The relay refuses writes once a room holds 500 records, and closes the socket that
    /// tried. Reconnecting only re-sends the refused change and is closed again, every 30
    /// seconds for the rest of the room's life, so a full room waits for the next launch
    /// or foreground instead.
    private static let storageFullSlug = "storage"
    private static let storageFullCode = 4005
    private static let maxStoredRecords = 500

    /// Arms the reconnect.
    ///
    /// Nearby peers never defer it. Bluetooth only carries status flips, so holding the
    /// relay off while a peer was in range stranded every added item, rename, cost and
    /// assignment on this phone for as long as the two stayed together.
    func scheduleReconnect() {
        guard isActive, reconnectTask == nil else { return }
        reconnectAttempt = min(reconnectAttempt + 1, 6)
        let backoff = min(pow(2.0, Double(reconnectAttempt)), 30.0)
        let delay = backoff + Double.random(in: 0...1)
        note("reconnect in \(String(format: "%.1f", delay))s")
        reconnectTask = Task { [weak self, delay] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            self.reconnectTask = nil
            guard self.isActive else { return }
            self.connect()
        }
    }

    public func note(_ message: String) {
        log.insert(message, at: 0)
        if log.count > 40 { log.removeLast() }
    }
}

// MARK: Entering and re-keying

@MainActor
extension SharedBuysSession {

    fileprivate func enter(
        _ key: Data,
        device: String? = nil,
        owner: String?,
        eventNumber: Int,
        nickname: String
    ) {
        sessionKey = key
        deviceAuthKey = SharedBuysCrypto.newDeviceAuthKey()
        deviceID = device ?? SharedBuysCrypto.deviceID(deviceAuthKey: deviceAuthKey)
        signingKey = SharedBuysCrypto.newSigningKey()
        agreementKey = SharedBuysCrypto.newAgreementKey()
        ownerDevice = owner
        self.eventNumber = eventNumber
        lastSeq = 0
        clock = 0
        changes = []
        persist()
        append(.memberJoined, itemID: "-", circleID: 0, text: nickname, value: actorPID)
        announceAgreementKey()
    }

    fileprivate var agreementPublicKeyText: String? {
        SharedBuysCrypto.agreementPublicKey(agreementKey: agreementKey)?.base64URL
    }

    fileprivate func announceAgreementKey() {
        guard let agreementPublicKeyText else { return }
        append(.memberKey, itemID: "-", circleID: 0, text: agreementPublicKeyText)
    }

    /// Removes a member by moving everyone else, and the list, to a room they have no key for.
    public func removeMember(_ pid: Int) {
        guard canRemoveMembers, pid != actorPID, let sessionKey, let roomID else { return }
        let actors = SharedBuyFold.deviceActors(from: changes)
        let recipients = SharedBuyFold.memberKeys(from: changes).filter { device, _ in
            device != deviceID && actors[device] != pid
        }
        let kept = Set(recipients.keys.compactMap { actors[$0] })
        let newKey = SharedBuysCrypto.newSessionKey()
        let newDevice = SharedBuysCrypto.newOwnerDeviceID()
        let (items, members, circles) = (items, members, relayedCircles)
        let images = items.compactMap { item in
            image(for: item).map { (image: $0, itemID: item.id, circleID: item.circleID) }
        }

        isRekeying = true
        let records = recipients.sorted { $0.key < $1.key }.compactMap { device, publicKey -> RelayRecord? in
            guard let publicKey = Data(base64URL: publicKey),
                  let box = SharedBuysCrypto.sealRekey(
                      sessionKey: newKey,
                      ownerDevice: newDevice,
                      publicKey: publicKey,
                      roomID: roomID,
                      deviceID: device
                  ),
                  let change = append(.rekey, itemID: device, circleID: 0, text: box.base64URL)
            else { return nil }
            return seal(change, sessionKey: sessionKey, roomID: roomID)
        }
        endActivity()
        leaveRelay(sending: records)
        enter(
            newKey,
            device: newDevice,
            owner: newDevice,
            eventNumber: eventNumber,
            nickname: members[actorPID] ?? nickname
        )
        carry(
            items: items,
            members: members.filter { $0.key != actorPID && kept.contains($0.key) },
            circles: circles
        )
        isRekeying = false

        for carried in images {
            imageSends[carried.itemID] = SharedBuyImageSend(image: carried.image, isFailed: false)
            SharedBuysUnsentImages.save(carried.image, itemID: carried.itemID)
        }
        carriedImages = images
        updateActivity()
        note("re-keyed \(records.count) members into room \(self.roomID ?? "?")")
        connect()
        startBluetooth()
    }

    /// Writes the current list into a new room, since nobody else can upload as this device.
    private func carry(items: [SharedBuyItem], members: [Int: String], circles: [Int: SharedBuyCircle]) {
        for (pid, name) in members.sorted(by: { $0.key < $1.key }) {
            append(.memberJoined, itemID: "-", circleID: 0, text: name, value: pid, actor: pid)
        }
        for circle in circles.values.sorted(by: { $0.id < $1.id }) {
            append(.circleInfo, itemID: "-", circleID: circle.id, text: circle.name, space: circle.space)
        }
        for item in items {
            let actor = item.lastTouchedBy
            append(
                .addItem, itemID: item.id, circleID: item.circleID,
                text: item.name, value: item.cost, actor: actor
            )
            if item.rawStatus != SharedBuyStatus.pending.rawValue {
                append(
                    .setStatus, itemID: item.id, circleID: item.circleID,
                    value: item.rawStatus, actor: actor
                )
            }
            if let assignee = item.assignee {
                append(
                    .setAssignee, itemID: item.id, circleID: item.circleID,
                    value: assignee, actor: actor
                )
            }
        }
    }

    private func leaveRelay(sending records: [RelayRecord] = []) {
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempt = 0
        flushTask?.cancel()
        flushTask = nil
        outbox = []
        stopBluetooth()
        serializeRelay { [relay] in await relay.disconnect(sending: records) }
        status = .idle
    }

    /// Moves to the room the owner re-keyed us into, if one of these changes says so.
    ///
    /// Only a `rekey` naming this device and written by the link's owner counts, and its
    /// signature was already checked on ingest. The owner carries the list across, so
    /// nothing is copied here.
    func followRekey(in added: [SharedBuyChange]) {
        guard let ownerDevice, ownerDevice != deviceID, let roomID,
              let rekey = added.first(where: {
                  $0.payload.kind == .rekey && $0.payload.itemID == deviceID && $0.device == ownerDevice
              }) else { return }
        guard let box = rekey.payload.text.flatMap({ Data(base64URL: $0) }),
              let opened = SharedBuysCrypto.openRekey(
                  box,
                  agreementKey: agreementKey,
                  roomID: roomID,
                  deviceID: deviceID
              ) else {
            note("could not open re-key")
            return
        }
        leaveRelay()
        enter(opened.sessionKey, owner: opened.ownerDevice, eventNumber: eventNumber, nickname: nickname)
        note("followed re-key into room \(self.roomID ?? "?")")
        connect()
        startBluetooth()
    }
}

// MARK: Item changes

@MainActor
public extension SharedBuysSession {

    /// Adds an item, carrying the circle's identity into the log the first time that
    /// circle appears in the room.
    ///
    /// `circleName` and `circleSpace` come from the caller's catalog database, which a
    /// guest does not have. Relayed once per circle rather than per item: the check is
    /// against the folded circle map, so it is idempotent across a restore and a
    /// second contributor adding from a circle someone else already introduced.
    @discardableResult
    public func addItem(
        name: String,
        cost: Int,
        circleID: Int,
        circleName: String? = nil,
        circleSpace: String? = nil
    ) -> String {
        let itemID = String(UUID().uuidString.prefix(8)).lowercased()
        if let circleName, !circleName.isEmpty, SharedBuyFold.circles(from: changes)[circleID] == nil {
            append(.circleInfo, itemID: "-", circleID: circleID, text: circleName, space: circleSpace)
        }
        append(.addItem, itemID: itemID, circleID: circleID, text: name, value: cost)
        append(.setAssignee, itemID: itemID, circleID: circleID, value: actorPID)
        return itemID
    }

    public func rename(itemID: String, circleID: Int, to name: String) {
        append(.renameItem, itemID: itemID, circleID: circleID, text: name)
    }

    func setStatus(itemID: String, circleID: Int, to rawStatus: Int) {
        append(.setStatus, itemID: itemID, circleID: circleID, value: rawStatus)
    }

    public func setCost(itemID: String, circleID: Int, to cost: Int) {
        append(.setCost, itemID: itemID, circleID: circleID, value: cost)
    }

    internal func recordImage(_ imageID: String, itemID: String, circleID: Int) {
        append(.setImage, itemID: itemID, circleID: circleID, text: imageID)
    }

    public func remove(itemID: String, circleID: Int) {
        append(.removeItem, itemID: itemID, circleID: circleID)
    }

    public func cycle(_ item: SharedBuyItem) {
        append(
            .setStatus,
            itemID: item.id,
            circleID: item.circleID,
            value: SharedBuyStatus.next(after: item.rawStatus).rawValue
        )
    }

    public func assign(_ item: SharedBuyItem, to pid: Int?) {
        append(.setAssignee, itemID: item.id, circleID: item.circleID, value: pid)
    }
}
