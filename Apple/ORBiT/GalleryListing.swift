import Foundation

/// A map this device published, with the owner key that lets it update or withdraw the map.
public struct GalleryListing: Codable, Hashable, Sendable {

    public enum Status: String, Decodable, Sendable {
        case pending
        case approved
        case rejected
    }

    public struct Review: Decodable, Sendable {
        public let status: Status
        public let isListed: Bool
    }

    public let id: String
    let ownerKey: Data

    public init() {
        id = SharedBuysCrypto.randomNonce(count: 16).map { String(format: "%02x", $0) }.joined()
        ownerKey = SharedBuysCrypto.randomNonce(count: 32)
    }

    /// Reads the map ID from `circles-app://gallery?i=<id>`.
    public static func id(in url: URL) -> String? {
        guard url.scheme == "circles-app", url.host() == "gallery",
              let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                  .queryItems?.first(where: { $0.name == "i" })?.value,
              id.wholeMatch(of: /[0-9a-f]{32}/) != nil else { return nil }
        return id
    }
}
