import Foundation

public struct MapLinkRelay: Sendable {

    public static let maxBytes = 10 * 1024 * 1024

    private struct Refusal: Decodable {
        var c: String
    }

    let baseURL: String

    public init(relayBaseURL: String) {
        baseURL = relayBaseURL.hasPrefix("ws") ? "http" + relayBaseURL.dropFirst(2) : relayBaseURL
    }

    public func url(for address: MapLinkAddress) -> URL? {
        URL(string: "\(baseURL)/m/\(address.id)#\(address.key.base64URL)")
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
        claim fields: [String: any Sendable] = [:], body: Data? = nil, isRetry: Bool = false
    ) async throws -> Data {
        guard let url = URL(string: "\(baseURL)/m/\(address.id)") else { throw MapLinkError.unavailable }
        var claim: [String: Any] = ["t": "drop", "op": operation, "ts": Int(Date.now.timeIntervalSince1970)]
        claim.merge(fields) { $1 }
        let claimData = try JSONSerialization.data(withJSONObject: claim)
        let evidence = await SharedBuysAttestation.shared.evidence(roomID: "m/\(address.id)", hello: claimData)

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpMethod = method
        request.setValue(claimData.base64URL, forHTTPHeaderField: "X-Circles-Drop")
        if let evidence {
            let data = try JSONSerialization.data(withJSONObject: evidence.frame)
            request.setValue(data.base64URL, forHTTPHeaderField: "X-Circles-Attest")
        }

        let (data, response): (Data, URLResponse)
        do {
            if let body {
                (data, response) = try await URLSession.shared.upload(for: request, from: body)
            } else {
                (data, response) = try await URLSession.shared.data(for: request)
            }
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw MapLinkError.unavailable
        }

        switch (response as? HTTPURLResponse)?.statusCode {
        case 200, 204:
            return data
        case 403:
            guard evidence != nil else { throw MapLinkError.unsupportedDevice }
            await SharedBuysAttestation.shared.invalidate()
            guard !isRetry else { throw MapLinkError.unsupportedDevice }
            return try await send(
                method, operation: operation, to: address, claim: fields, body: body, isRetry: true
            )
        case 404 where (try? JSONDecoder().decode(Refusal.self, from: data))?.c == "unknown":
            throw MapLinkError.notFound
        case 413:
            throw MapLinkError.tooLarge
        default:
            throw MapLinkError.unavailable
        }
    }
}

@MainActor
public extension SharedBuysSession {

    /// Waits for the relay address, which a link opened at launch can arrive before.
    func mapLinkRelay() async -> MapLinkRelay {
        let deadline = ContinuousClock.now + .seconds(15)
        while !isRelayConfigured, ContinuousClock.now < deadline, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
        }
        return MapLinkRelay(relayBaseURL: relayBaseURL)
    }
}
