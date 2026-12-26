import CryptoKit
import Foundation

public struct MapLinkAddress: Codable, Hashable, Sendable {

    static let keyInfo = "circles-map/v1/link"
    static let keyLength = 16

    let id: String
    let key: Data

    init() {
        id = SharedBuysCrypto.randomNonce(count: 16).map { String(format: "%02x", $0) }.joined()
        key = SharedBuysCrypto.randomNonce(count: Self.keyLength)
    }

    /// Reads `https://<relay>/m/<id>#<key>` and `circles-app://map?i=<id>&k=<key>`.
    public init?(url: URL) {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let id: String?, key: String?
        switch url.scheme {
        case "https" where url.path().hasPrefix("/m/"):
            id = url.lastPathComponent
            key = components?.fragment
        case "circles-app" where url.host() == "map":
            id = components?.queryItems?.first { $0.name == "i" }?.value
            key = components?.queryItems?.first { $0.name == "k" }?.value
        default:
            return nil
        }
        guard let id, id.wholeMatch(of: /[0-9a-f]{32}/) != nil,
              let key = key.flatMap(Data.init(base64URL:)), key.count == Self.keyLength else { return nil }
        self.id = id
        self.key = key
    }

    func seal(_ file: Data) throws -> Data {
        guard let sealed = try AES.GCM.seal(file, using: sealingKey, authenticating: Data(id.utf8)).combined else {
            throw MapLinkError.damaged
        }
        return sealed
    }

    func open(_ sealed: Data) throws -> Data {
        guard let box = try? AES.GCM.SealedBox(combined: sealed),
              let file = try? AES.GCM.open(box, using: sealingKey, authenticating: Data(id.utf8)) else {
            throw MapLinkError.damaged
        }
        return file
    }

    private var sealingKey: SymmetricKey {
        SharedBuysCrypto.derive(Self.keyInfo, from: key)
    }
}

/// A link this device made, with the owner key that lets it replace or delete the map.
public struct MapLink: Codable, Hashable, Sendable {

    public let address: MapLinkAddress
    public var expires: Date
    let ownerKey: Data

    public init(expires: Date) {
        address = MapLinkAddress()
        ownerKey = SharedBuysCrypto.randomNonce(count: 32)
        self.expires = expires
    }
}

public enum MapLinkError: Error {
    case notFound
    case tooLarge
    case unsupportedDevice
    case unavailable
    case damaged
}
