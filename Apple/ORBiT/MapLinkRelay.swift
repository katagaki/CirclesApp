import Foundation

public struct MapLinkRelay: Sendable {

    public static let maxBytes = 10 * 1024 * 1024

    private let requester: RelayRequester

    public init(relayBaseURL: String) {
        requester = RelayRequester(relayBaseURL: relayBaseURL)
    }

    public func url(for address: MapLinkAddress) -> URL? {
        URL(string: "\(requester.baseURL)/m/\(address.id)#\(address.key.base64URL)")
    }

    public func upload(_ file: Data, to link: MapLink) async throws {
        let sealed = try link.address.seal(file)
        guard sealed.count <= Self.maxBytes else { throw MapLinkError.tooLarge }
        _ = try await send("PUT", operation: "put", to: link.address, claim: [
            "o": link.ownerKey.base64URL, "n": sealed.count, "e": Int(link.expires.timeIntervalSince1970)
        ], body: sealed)
    }

    public func download(_ address: MapLinkAddress) async throws -> Data {
        try address.open(try await send("GET", operation: "get", to: address))
    }

    public func delete(_ link: MapLink) async throws {
        do {
            _ = try await send("DELETE", operation: "del", to: link.address, claim: ["o": link.ownerKey.base64URL])
        } catch MapLinkError.notFound {
            return
        }
    }

    private func send(
        _ method: String, operation: String, to address: MapLinkAddress,
        claim: [String: any Sendable] = [:], body: Data? = nil
    ) async throws -> Data {
        var fields = claim
        fields["t"] = "drop"
        fields["op"] = operation
        return try await requester.send(
            method, path: "/m/\(address.id)", scope: "m/\(address.id)",
            header: "X-Circles-Drop", claim: fields, body: body
        )
    }
}

@MainActor
extension SharedBuysSession {

    public func mapLinkRelay() async -> MapLinkRelay {
        await waitForRelayAddress()
        return MapLinkRelay(relayBaseURL: relayBaseURL)
    }

    /// A link opened at launch can arrive before the relay address does.
    func waitForRelayAddress() async {
        let deadline = ContinuousClock.now + .seconds(15)
        while !isRelayConfigured, ContinuousClock.now < deadline, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }
}
