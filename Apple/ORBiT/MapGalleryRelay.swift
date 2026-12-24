import Foundation

public struct MapGalleryRelay: Sendable {

    public static let maxBytes = 1024 * 1024

    private let requester: RelayRequester

    init(relayBaseURL: String) {
        requester = RelayRequester(relayBaseURL: relayBaseURL)
    }

    public var galleryURL: URL? {
        URL(string: "\(requester.baseURL)/gallery")
    }

    public func url(for listing: GalleryListing) -> URL? {
        URL(string: "\(requester.baseURL)/gallery/\(listing.id)")
    }

    public func map(id: String) async throws -> Data {
        try await requester.get("/gallery/\(id).json")
    }

    public func publish(_ map: Data, as listing: GalleryListing) async throws {
        guard map.count <= Self.maxBytes else { throw MapLinkError.tooLarge }
        _ = try await send("PUT", operation: "put", listing, claim: ["n": map.count], body: map)
    }

    public func review(of listing: GalleryListing) async throws -> GalleryListing.Review {
        let data = try await send("GET", operation: "get", listing)
        guard let review = try? JSONDecoder().decode(GalleryListing.Review.self, from: data) else {
            throw MapLinkError.unavailable
        }
        return review
    }

    public func withdraw(_ listing: GalleryListing) async throws {
        do {
            _ = try await send("DELETE", operation: "del", listing)
        } catch MapLinkError.notFound {
            return
        }
    }

    private func send(
        _ method: String, operation: String, _ listing: GalleryListing,
        claim: [String: any Sendable] = [:], body: Data? = nil
    ) async throws -> Data {
        var fields = claim
        fields["t"] = "gallery"
        fields["op"] = operation
        fields["o"] = listing.ownerKey.base64URL
        return try await requester.send(
            method, path: "/gallery/\(listing.id)", scope: "g/\(listing.id)",
            header: "X-Circles-Gallery", claim: fields, body: body
        )
    }
}

@MainActor
public extension SharedBuysSession {

    func mapGalleryRelay() async -> MapGalleryRelay {
        await waitForRelayAddress()
        return MapGalleryRelay(relayBaseURL: relayBaseURL)
    }
}
