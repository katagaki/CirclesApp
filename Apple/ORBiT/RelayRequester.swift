import Foundation

/// Sends attested claims to the relay over HTTP.
struct RelayRequester: Sendable {

    private struct Refusal: Decodable {
        var c: String
    }

    let baseURL: String

    init(relayBaseURL: String) {
        baseURL = relayBaseURL.hasPrefix("ws") ? "http" + relayBaseURL.dropFirst(2) : relayBaseURL
    }

    func send(
        _ method: String, path: String, scope: String, header: String,
        claim fields: [String: any Sendable], body: Data? = nil, isRetry: Bool = false
    ) async throws -> Data {
        var claim: [String: Any] = ["ts": Int(Date.now.timeIntervalSince1970)]
        claim.merge(fields) { $1 }
        let claimData = try JSONSerialization.data(withJSONObject: claim)
        let evidence = await SharedBuysAttestation.shared.evidence(roomID: scope, hello: claimData)

        var request = try request(method, path: path)
        request.setValue(claimData.base64URL, forHTTPHeaderField: header)
        if let evidence {
            let data = try JSONSerialization.data(withJSONObject: evidence.frame)
            request.setValue(data.base64URL, forHTTPHeaderField: "X-Circles-Attest")
        }

        let (data, status) = try await response(to: request, body: body)
        guard status == 403 else { return try Self.accepted(data, status: status) }
        guard evidence != nil else { throw MapLinkError.unsupportedDevice }
        await SharedBuysAttestation.shared.invalidate()
        guard !isRetry else { throw MapLinkError.unsupportedDevice }
        return try await send(
            method, path: path, scope: scope, header: header, claim: fields, body: body, isRetry: true
        )
    }

    func get(_ path: String) async throws -> Data {
        let (data, status) = try await response(to: try request("GET", path: path), body: nil)
        return try Self.accepted(data, status: status)
    }

    private func request(_ method: String, path: String) throws -> URLRequest {
        guard let url = URL(string: baseURL + path) else { throw MapLinkError.unavailable }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpMethod = method
        return request
    }

    private func response(to request: URLRequest, body: Data?) async throws -> (Data, Int) {
        do {
            let (data, response) = if let body {
                try await URLSession.shared.upload(for: request, from: body)
            } else {
                try await URLSession.shared.data(for: request)
            }
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw MapLinkError.unavailable
        }
    }

    private static func accepted(_ data: Data, status: Int) throws -> Data {
        switch status {
        case 200, 204: return data
        case 404 where (try? JSONDecoder().decode(Refusal.self, from: data))?.c == "unknown":
            throw MapLinkError.notFound
        case 413: throw MapLinkError.tooLarge
        default: throw MapLinkError.unavailable
        }
    }
}
