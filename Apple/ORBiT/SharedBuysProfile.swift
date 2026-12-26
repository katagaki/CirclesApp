#if SHARED_BUYS_BLUETOOTH
import CoreBluetooth
#endif
import CryptoKit
import Foundation

enum SharedBuysProfile {

#if SHARED_BUYS_BLUETOOTH
    nonisolated(unsafe) static let serviceUUID = CBUUID(string: "A7C1F2E0-5B3D-4E8A-9F16-3C2D8E4B7A90")
    nonisolated(unsafe) static let inboxUUID = CBUUID(string: "A7C1F2E1-5B3D-4E8A-9F16-3C2D8E4B7A90")
    nonisolated(unsafe) static let outboxUUID = CBUUID(string: "A7C1F2E2-5B3D-4E8A-9F16-3C2D8E4B7A90")
#endif

    static let advertisementWindow: TimeInterval = 900.0
    static let maxPayloadPerChunk = 160
    static let frameHeaderLength = 4
    static let frameMagic: UInt8 = 0x01
    static let advertisementLength = 6

    /// The body a chunk may carry over a link whose maximum write is `writeLength`.
    ///
    /// Never larger than `maxPayloadPerChunk`, and never smaller than one byte, so a
    /// miserly link produces many small chunks instead of silent truncation.
    static func payloadLimit(forWriteLength writeLength: Int) -> Int {
        max(1, min(maxPayloadPerChunk, writeLength - frameHeaderLength))
    }

    static func sessionTag(sessionKey: Data, at date: Date = .now) -> Data {
        SharedBuysCrypto.rollingTag(sessionKey: sessionKey, window: window(at: date))
    }

    static func window(at date: Date) -> Int {
        Int(date.timeIntervalSince1970 / advertisementWindow)
    }

    static func acceptedTags(sessionKey: Data, at date: Date = .now) -> [Data] {
        let current = window(at: date)
        return [current - 1, current, current + 1].map {
            SharedBuysCrypto.rollingTag(sessionKey: sessionKey, window: $0)
        }
    }

    // MARK: Advertisement

    /// The rolling tag scopes discovery to this room without making a device trackable.
    static func advertisement(sessionKey: Data, digest: Data, at date: Date = .now) -> Data {
        var value = sessionTag(sessionKey: sessionKey, at: date)
        value.append(digest.prefix(4))
        while value.count < advertisementLength { value.append(0) }
        return value.prefix(advertisementLength)
    }

    /// iOS cannot advertise service data, so it carries the same bytes as a local name.
    static func localName(sessionKey: Data, digest: Data, at date: Date = .now) -> String {
        advertisement(sessionKey: sessionKey, digest: digest, at: date)
            .map { String(format: "%02x", $0) }.joined()
    }

    /// Reads the advertisement out of whichever field the peer's platform could use.
    static func advertisement(serviceData: Data?, localName: String?) -> Data? {
        if let serviceData, serviceData.count == advertisementLength { return serviceData }
        guard let localName, localName.count == advertisementLength * 2,
              let value = Data(hex: localName), value.count == advertisementLength
        else { return nil }
        return value
    }

    static func digest(in advertisement: Data) -> Data {
        Data(advertisement.dropFirst(2))
    }
}

/// Mutual proof of the room key. The two MAC labels differ so an answer cannot be reflected.
enum SharedBuysHandshake {

    static let challengeMagic: UInt8 = 0x03
    static let responseMagic: UInt8 = 0x04
    static let confirmMagic: UInt8 = 0x05
    static let nonceLength = 8
    static let macLength = 8

    enum Frame: Equatable {
        case challenge(nonce: Data)
        case response(nonce: Data, mac: Data)
        case confirm(mac: Data)
    }

    static func key(sessionKey: Data) -> SymmetricKey {
        SharedBuysCrypto.derive(SharedBuysCrypto.handshakeInfo, from: sessionKey)
    }

    static func nonce() -> Data { SharedBuysCrypto.randomNonce(count: nonceLength) }

    static func challenge(nonce: Data) -> Data { Data([challengeMagic]) + nonce }

    static func response(challenge: Data, nonce: Data, key: SymmetricKey) -> Data {
        Data([responseMagic]) + nonce + mac("resp", challenge: challenge, response: nonce, key: key)
    }

    static func confirm(challenge: Data, response: Data, key: SymmetricKey) -> Data {
        Data([confirmMagic]) + mac("conf", challenge: challenge, response: response, key: key)
    }

    static func verifiesResponse(_ mac: Data, challenge: Data, response: Data, key: SymmetricKey) -> Bool {
        SharedBuysCrypto.constantTimeEqual(
            mac,
            Self.mac("resp", challenge: challenge, response: response, key: key)
        )
    }

    static func verifiesConfirm(_ mac: Data, challenge: Data, response: Data, key: SymmetricKey) -> Bool {
        SharedBuysCrypto.constantTimeEqual(
            mac,
            Self.mac("conf", challenge: challenge, response: response, key: key)
        )
    }

    /// Reads a handshake frame, told apart from chunk frames (`0x01`) by first byte and
    /// exact length.
    static func parse(_ frame: Data) -> Frame? {
        let bytes = [UInt8](frame)
        guard let magic = bytes.first else { return nil }
        let body = bytes.dropFirst()
        switch (magic, bytes.count) {
        case (challengeMagic, 1 + nonceLength):
            return .challenge(nonce: Data(body))
        case (responseMagic, 1 + nonceLength + macLength):
            return .response(nonce: Data(body.prefix(nonceLength)), mac: Data(body.suffix(macLength)))
        case (confirmMagic, 1 + macLength):
            return .confirm(mac: Data(body))
        default:
            return nil
        }
    }

    private static func mac(_ label: String, challenge: Data, response: Data, key: SymmetricKey) -> Data {
        let input = Data(label.utf8) + challenge + response
        return Data(HMAC<SHA256>.authenticationCode(for: input, using: key)).prefix(macLength)
    }
}

enum SharedBuysDigest {

    static func value(of vector: [String: Int]) -> UInt32 {
        var hash: UInt32 = 2166136261
        for key in vector.keys.sorted() {
            for byte in Array(key.utf8) {
                hash = (hash ^ UInt32(byte)) &* 16777619
            }
            let seq = UInt32(truncatingIfNeeded: vector[key] ?? 0)
            for shift in stride(from: 0, to: 32, by: 8) {
                hash = (hash ^ ((seq >> UInt32(shift)) & 0xFF)) &* 16777619
            }
        }
        return hash
    }

    static func data(of vector: [String: Int]) -> Data {
        var value = value(of: vector).bigEndian
        return Data(bytes: &value, count: 4)
    }
}

/// Java's `String.hashCode`, so Android picks the same colour.
public enum SharedBuysPalette {

    public static func index(for nickname: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        var hash: Int32 = 0
        for unit in nickname.utf16 { hash = 31 &* hash &+ Int32(unit) }
        return Int(hash.magnitude % UInt32(count))
    }
}

enum SharedBuysFraming {

    /// `limit` is the size the link negotiated; anything larger is silently truncated.
    static func chunks(of payload: Data, messageID: UInt8, limit: Int = SharedBuysProfile.maxPayloadPerChunk) -> [Data] {
        guard !payload.isEmpty, limit > 0 else { return [] }
        var slices: [Data] = []
        var index = payload.startIndex
        while index < payload.endIndex {
            let end = payload.index(index, offsetBy: limit, limitedBy: payload.endIndex) ?? payload.endIndex
            slices.append(payload[index..<end])
            index = end
        }
        // The chunk index and count are single bytes.
        guard slices.count <= 255 else { return [] }
        let count = UInt8(slices.count)
        return slices.enumerated().map { offset, slice in
            var frame = Data([SharedBuysProfile.frameMagic, messageID, UInt8(offset), count])
            frame.append(slice)
            return frame
        }
    }

    /// Partial messages, held until every chunk of one arrives.
    ///
    /// The message id is a byte, so it wraps every 256 sends and a partial message can
    /// meet a later, unrelated one under the same id. Buffers are therefore bounded and
    /// expiring: a partial that never completes cannot survive to corrupt a reuse of its
    /// id, and a peer that walks out of range mid-message cannot leak memory.
    struct Reassembler {
        static let maxPartials = 4
        static let lifetime: TimeInterval = 10.0

        private struct Partial {
            var parts: [Int: Data]
            var count: Int
            var touched: Date
        }

        private var buffers: [UInt8: Partial] = [:]

        mutating func accept(_ frame: Data, at now: Date = .now) -> Data? {
            guard frame.count > 4, frame[frame.startIndex] == SharedBuysProfile.frameMagic else { return nil }
            let messageID = frame[frame.startIndex + 1]
            let index = Int(frame[frame.startIndex + 2])
            let count = Int(frame[frame.startIndex + 3])
            guard count > 0, index < count else { return nil }

            buffers = buffers.filter { now.timeIntervalSince($0.value.touched) < Self.lifetime }
            var partial = buffers[messageID] ?? Partial(parts: [:], count: count, touched: now)
            // A different chunk count under a known id means the id was reused rather
            // than continued, so the old parts are stale.
            if partial.count != count { partial = Partial(parts: [:], count: count, touched: now) }
            partial.parts[index] = frame.suffix(from: frame.startIndex + 4)
            partial.touched = now

            guard partial.parts.count == count else {
                buffers[messageID] = partial
                if buffers.count > Self.maxPartials,
                   let oldest = buffers.min(by: { $0.value.touched < $1.value.touched })?.key {
                    buffers[oldest] = nil
                }
                return nil
            }
            buffers[messageID] = nil
            var payload = Data()
            for position in 0..<count {
                guard let part = partial.parts[position] else { return nil }
                payload.append(part)
            }
            return payload
        }
    }
}
