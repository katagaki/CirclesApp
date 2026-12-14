import CloudKit
import Foundation
import KeychainAccess
import Reachability
import RADiUS

@Observable
@MainActor
class Authenticator {

    @ObservationIgnored let keychain = Keychain(service: "com.tsubuzaki.CiRCLES").accessibility(.afterFirstUnlock)
    @ObservationIgnored let keychainAuthTokenKey: String = "CircleMsAuthToken"
    @ObservationIgnored let keychainClientKey: String = "OpenIDClientConfig"
    @ObservationIgnored let tokenExpiryDateKey: String = "Auth.TokenExpiryDate"
    @ObservationIgnored let hasAuthenticatedOnceKey: String = "Auth.HasAuthenticatedOnce"
    @ObservationIgnored let lastSuccessfulAuthDateKey: String = "Auth.LastSuccessfulAuthDate"
    @ObservationIgnored let useWithoutAccountKey: String = "Auth.UseWithoutAccount"
    @ObservationIgnored let databaseInitializedKey: String = "Database.Initialized"
    @ObservationIgnored let offlineModeExpiryDateKey: String = "OfflineMode.ExpiryDate"
    @ObservationIgnored let offlineModeDuration: TimeInterval = 259200
    @ObservationIgnored let remoteConfigFetchDateKey: String = "RemoteConfig.LastFetchDate"
    @ObservationIgnored let remoteConfigFetchInterval: TimeInterval = 604800
    @ObservationIgnored let proactiveRefreshLeadTime: TimeInterval = 4 * 3600
    @ObservationIgnored let backgroundRefreshLeadTime: TimeInterval = 8 * 3600
    @ObservationIgnored let reachability = try? Reachability()

    var isAuthenticating: Bool = false
    var didFinishAuthenticating: Bool = false
    var isWaitingForAuthenticationCode: Bool = false
    var isReady: Bool = false
    var onlineState: OnlineState = .undetermined
    var isOfflineModeActive: Bool = false
    var isUsingWithoutAccount: Bool = false

    var code: String?
    var token: OpenIDToken?
    var tokenExpiryDate: Date = .distantFuture

    var authBroadcastMessage: String?
    var isLoginAvailable: Bool = true
    var isAuthEnabled: Bool = true
    var isFetchingLoginInformation: Bool = false

    @ObservationIgnored var client: OpenIDClient?
    @ObservationIgnored private var isPrefetchingCredentials: Bool = false
    @ObservationIgnored private var hasStartedReachability: Bool = false
    @ObservationIgnored private var activeRefreshTask: Task<Void, Never>?

    var shouldProactivelyRefresh: Bool {
        tokenExpiryDate.addingTimeInterval(-proactiveRefreshLeadTime) < .now
    }

    var canLogin: Bool {
        isAuthEnabled && isLoginAvailable && client != nil
    }

    var authURL: URL? {
        guard let client else { return nil }
        let baseURL = circleMsAuthEndpoint.appending(path: "OAuth2")
        let responseType = "code"
        let clientID = client.id
        let redirectURI = client.redirectURL
        let state = "auth"
        let scope = "circle_read circle_write favorite_read favorite_write user_info"

        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: true)
        components?.queryItems = [
            URLQueryItem(name: "response_type", value: responseType),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "scope", value: scope)
        ]

        return components?.url
    }

    init() {
        self.client = nil
        if UserDefaults.standard.bool(forKey: "Guest.IsActive") {
            UserDefaults.standard.removeObject(forKey: "Guest.IsActive")
            UserDefaults.standard.removeObject(forKey: "Guest.Nickname")
            UserDefaults.standard.set(true, forKey: useWithoutAccountKey)
        }
        if UserDefaults.standard.bool(forKey: useWithoutAccountKey) {
            isUsingWithoutAccount = true
        } else if let offlineModeExpiryDate = UserDefaults.standard.object(forKey: offlineModeExpiryDateKey) as? Date {
            if offlineModeExpiryDate > .now {
                isOfflineModeActive = true
            } else {
                exitOfflineMode()
            }
        }
    }

    func refreshLoginInformation() async {
        guard !isFetchingLoginInformation else { return }
        isFetchingLoginInformation = true
        defer { isFetchingLoginInformation = false }
        async let broadcastMessage: Void = refreshBroadcastMessage()
        async let clientConfig: Void = refreshClientConfigIfNeeded()
        _ = await (broadcastMessage, clientConfig)
    }

    func refreshBroadcastMessage() async {
        let provider = RemoteConfigProvider.shared

        guard await provider.accountStatus() == .available else {
            if client == nil {
                let isJapanese = Locale.current.language.languageCode?.identifier == "ja"
                self.authBroadcastMessage = isJapanese
                    ? "ログインするには、iCloudにサインインしてください。"
                    : "Please sign in to iCloud to continue."
            }
            return
        }

        switch await provider.fetchBroadcastMessage() {
        case .found(let message, let authEnabled):
            self.authBroadcastMessage = message
            self.isLoginAvailable = true
            self.isAuthEnabled = authEnabled
        case .notFound:
            if client == nil {
                let isJapanese = Locale.current.language.languageCode?.identifier == "ja"
                self.authBroadcastMessage = isJapanese
                    ? "現在ログインはご利用いただけません。しばらくしてからもう一度お試しください。"
                    : "Login is currently unavailable. Please try again later."
                self.isLoginAvailable = false
            }
        case .failed:
            break
        }
    }

    func refreshClientConfigIfNeeded() async {
        if client != nil,
           let lastFetch = UserDefaults.standard.object(forKey: remoteConfigFetchDateKey) as? Date,
           lastFetch.addingTimeInterval(remoteConfigFetchInterval) > .now {
            return
        }

        let provider = RemoteConfigProvider.shared
        guard await provider.accountStatus() == .available else { return }

        do {
            let config = try await provider.fetch()
            if let id = config.clientID,
               let secret = config.clientSecret,
               let redirectURL = config.redirectURL {
                let client = OpenIDClient(id: id, secret: secret, redirectURL: redirectURL)
                self.client = client
                cacheClientToKeychain(client)
            }
            UserDefaults.standard.set(Date.now, forKey: remoteConfigFetchDateKey)
        } catch {
            debugPrint("Remote config fetch failed: \(error.localizedDescription)")
        }
    }

    private func cacheClientToKeychain(_ client: OpenIDClient) {
        if let data = try? JSONEncoder().encode(client),
           let string = String(data: data, encoding: .utf8) {
            try? keychain.set(string, key: keychainClientKey)
        }
    }

    private func restoreClientFromKeychain() -> OpenIDClient? {
        if let string = try? keychain.get(keychainClientKey),
           let data = string.data(using: .utf8),
           let client = try? JSONDecoder().decode(OpenIDClient.self, from: data) {
            return client
        }
        return nil
    }

    func setupReachability() {
        guard !hasStartedReachability else { return }
        hasStartedReachability = true

        if let reachability {
            reachability.whenReachable = { [weak self] _ in
                Task { await self?.handleReachable() }
            }
            reachability.whenUnreachable = { [weak self] _ in
                Task { self?.handleUnreachable() }
            }
            try? reachability.startNotifier()
        }

        let isConnected = reachability.map { $0.connection != .unavailable } ?? false
        let keychainService = "com.tsubuzaki.CiRCLES"
        let clientKey = keychainClientKey
        let tokenKey = keychainAuthTokenKey
        let storedExpiry = UserDefaults.standard.object(forKey: tokenExpiryDateKey) as? Date
        isPrefetchingCredentials = true

        Task.detached(priority: .userInitiated) { [weak self] in
            let keychain = Keychain(service: keychainService).accessibility(.afterFirstUnlock)
            let decoder = JSONDecoder()
            let restoredClient: OpenIDClient? = {
                guard let string = try? keychain.get(clientKey),
                      let data = string.data(using: .utf8) else { return nil }
                return try? decoder.decode(OpenIDClient.self, from: data)
            }()
            let restoredToken: OpenIDToken? = {
                guard let string = try? keychain.get(tokenKey),
                      let data = string.data(using: .utf8) else { return nil }
                return try? decoder.decode(OpenIDToken.self, from: data)
            }()
            await MainActor.run {
                guard let self else { return }
                self.isPrefetchingCredentials = false
                if self.client == nil {
                    self.client = restoredClient
                }
                self.bootstrap(
                    isConnected: self.onlineState == .undetermined ? isConnected : (self.onlineState == .online),
                    hasPrefetchedCredentials: true,
                    prefetchedToken: restoredToken,
                    prefetchedExpiry: storedExpiry
                )
            }
        }
    }

    func bootstrap(
        isConnected: Bool,
        hasPrefetchedCredentials: Bool = false,
        prefetchedToken: OpenIDToken? = nil,
        prefetchedExpiry: Date? = nil
    ) {
        guard !isReady else { return }
        onlineState = isConnected ? .online : .offline

        if isUsingWithoutAccount {
            isAuthenticating = false
            isReady = true
            return
        }

        if isOfflineModeActive {
            restoreOfflineModeSession(
                hasPrefetchedCredentials: hasPrefetchedCredentials,
                prefetchedToken: prefetchedToken,
                prefetchedExpiry: prefetchedExpiry
            )
            isReady = true
            return
        }

        let storedToken = hasPrefetchedCredentials ? prefetchedToken : loadStoredToken()
        let storedExpiry = hasPrefetchedCredentials
            ? prefetchedExpiry
            : (UserDefaults.standard.object(forKey: tokenExpiryDateKey) as? Date)

        if let storedToken, let storedExpiry, storedExpiry > .now {
            self.token = storedToken
            self.tokenExpiryDate = storedExpiry
            UserDefaults.standard.set(true, forKey: hasAuthenticatedOnceKey)
            if UserDefaults.standard.object(forKey: lastSuccessfulAuthDateKey) == nil {
                UserDefaults.standard.set(Date.now, forKey: lastSuccessfulAuthDateKey)
            }
            if isConnected && shouldProactivelyRefresh {
                Task { await refreshAuthenticationToken() }
            }
        } else if let storedToken, !storedToken.refreshToken.isEmpty {
            // Access token has expired, but we still have a refresh token: keep the session
            // and attempt to renew it rather than wiping credentials and forcing re-login.
            self.token = storedToken
            self.tokenExpiryDate = storedExpiry ?? .distantPast
            UserDefaults.standard.set(true, forKey: hasAuthenticatedOnceKey)
            if isConnected {
                Task { await refreshAuthenticationToken() }
            }
        } else if !isConnected {
            if let storedToken, !storedToken.accessToken.isEmpty {
                token = storedToken
                tokenExpiryDate = storedExpiry ?? .distantPast
            } else {
                useOfflineAuthenticationToken()
            }
        } else {
            resetAuthentication()
        }

        isReady = true
    }

    private func handleReachable() async {
        onlineState = .online
        if isPrefetchingCredentials { return }
        if !isReady {
            bootstrap(isConnected: true)
            return
        }
        if !isOfflineModeActive && !isUsingWithoutAccount,
           let token, (!token.accessToken.isEmpty || !token.refreshToken.isEmpty),
           shouldProactivelyRefresh {
            await refreshAuthenticationToken()
        }
    }

    private func handleUnreachable() {
        onlineState = .offline
        if isPrefetchingCredentials { return }
        if !isReady {
            bootstrap(isConnected: false)
            return
        }
        guard !isUsingWithoutAccount else { return }
        useOfflineAuthenticationToken()
    }

    func restoreAuthenticationFromKeychainAndDefaults() -> Bool {
        if let tokenExpiryDate = UserDefaults.standard.object(forKey: tokenExpiryDateKey) as? Date,
           tokenExpiryDate > .now,
           let tokenInKeychain = try? keychain.get(keychainAuthTokenKey),
           let tokenData = tokenInKeychain.data(using: .utf8),
           let token = try? JSONDecoder().decode(OpenIDToken.self, from: tokenData) {
            self.token = token
            self.tokenExpiryDate = tokenExpiryDate
            UserDefaults.standard.set(true, forKey: hasAuthenticatedOnceKey)
            return true
        }
        return false
    }

    func loadStoredToken() -> OpenIDToken? {
        if let tokenInKeychain = try? keychain.get(keychainAuthTokenKey),
           let tokenData = tokenInKeychain.data(using: .utf8),
           let token = try? JSONDecoder().decode(OpenIDToken.self, from: tokenData) {
            return token
        }
        return nil
    }

    func resetAuthentication() {
        code = nil
        token = nil
        try? keychain.remove(keychainAuthTokenKey)
        UserDefaults.standard.removeObject(forKey: tokenExpiryDateKey)
        tokenExpiryDate = .distantFuture
        isAuthenticating = true
    }

    func getAuthenticationCode(from url: URL) {
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
           let queryItems = components.queryItems {
            var parameters: [String: String] = [:]
            for item in queryItems {
                if let value = item.value {
                    parameters[item.name] = value
                }
            }
            if let code = parameters["code"],
               let state = parameters["state"],
               state == "auth" {
                self.code = code
                self.isWaitingForAuthenticationCode = false
            }
        }
    }

    private func ensureClientLoaded(allowRemoteFetch: Bool) async -> OpenIDClient? {
        if let client { return client }
        let clientKey = keychainClientKey
        let restored = await Task.detached(priority: .userInitiated) { () -> OpenIDClient? in
            let keychain = Keychain(service: "com.tsubuzaki.CiRCLES").accessibility(.afterFirstUnlock)
            guard let string = try? keychain.get(clientKey),
                  let data = string.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(OpenIDClient.self, from: data)
        }.value
        if let restored {
            self.client = restored
            return restored
        }
        if allowRemoteFetch {
            await refreshClientConfigIfNeeded()
        }
        return self.client
    }

    func getAuthenticationToken() async {
        guard let client = await ensureClientLoaded(allowRemoteFetch: true) else {
            self.isAuthenticating = true
            return
        }
        let request = urlRequestForToken(
            parameters: [
                "grant_type": "authorization_code",
                "code": code ?? ""
            ],
            client: client
        )

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            if decodeAuthenticationToken(data: data) {
                UserDefaults.standard.removeObject(forKey: useWithoutAccountKey)
                self.isUsingWithoutAccount = false
                self.isAuthenticating = false
            } else {
                self.code = nil
                self.token = nil
                self.isAuthenticating = true
            }
        } catch {
            self.isAuthenticating = true
        }
    }

    func useOfflineAuthenticationToken() {
        if token == nil {
            self.token = OpenIDToken()
        }
    }

    func refreshAuthenticationToken() async {
        if let activeRefreshTask {
            await activeRefreshTask.value
            return
        }
        let task = Task { @MainActor in
            await performTokenRefresh(isBackground: false)
        }
        activeRefreshTask = task
        await task.value
        activeRefreshTask = nil
    }

    func refreshAuthenticationTokenInBackground() async {
        guard !isOfflineModeActive && !isUsingWithoutAccount else { return }
        if let activeRefreshTask {
            await activeRefreshTask.value
            return
        }
        let task = Task { @MainActor in
            await performTokenRefresh(isBackground: true)
        }
        activeRefreshTask = task
        await task.value
        activeRefreshTask = nil
    }

    private func performTokenRefresh(isBackground: Bool) async {
        if token == nil {
            token = loadStoredToken()
            if let storedExpiry = UserDefaults.standard.object(forKey: tokenExpiryDateKey) as? Date {
                tokenExpiryDate = storedExpiry
            }
        }

        if isBackground, tokenExpiryDate.addingTimeInterval(-backgroundRefreshLeadTime) > .now {
            return
        }

        guard let refreshToken = token?.refreshToken, !refreshToken.isEmpty else {
            if !isBackground && onlineState == .online {
                self.isAuthenticating = true
            }
            return
        }

        guard let client = await ensureClientLoaded(allowRemoteFetch: !isBackground) else {
            // Cannot authenticate the refresh request without client credentials; keep the
            // stored token and retry once client configuration is available.
            return
        }

        let request = urlRequestForToken(
            parameters: [
                "grant_type": "refresh_token",
                "refresh_token": refreshToken
            ],
            client: client,
            timeoutInterval: isBackground ? 10.0 : circleMsTokenTimeout
        )

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 400 || httpResponse.statusCode == 401 {
                    if !isBackground {
                        resetAuthentication()
                    }
                    return
                }
                guard (200..<300).contains(httpResponse.statusCode) else {
                    return
                }
            }
            _ = decodeAuthenticationToken(data: data)
        } catch {
            // Transient failure (timeout, offline, captive portal): keep the existing
            // token and retry later rather than forcing re-login. Only a decisive 400/401
            // (handled above) clears authentication.
        }
    }

    @discardableResult
    func decodeAuthenticationToken(data: Data) -> Bool {
        guard let token = try? JSONDecoder().decode(OpenIDToken.self, from: data) else {
            return false
        }
        self.token = token
        self.updateTokenExpiryDate(from: token)
        if let tokenEncoded = try? JSONEncoder().encode(token),
           let tokenString = String(data: tokenEncoded, encoding: .utf8) {
            try? keychain.set(tokenString, key: keychainAuthTokenKey)
        }
        UserDefaults.standard.set(true, forKey: hasAuthenticatedOnceKey)
        UserDefaults.standard.set(Date.now, forKey: lastSuccessfulAuthDateKey)
        return true
    }

    func updateTokenExpiryDate(from token: OpenIDToken) {
        let expiresIn = max(0, (Int(token.expiresIn) ?? 0) - 3600)
        let tokenExpiryDate = Calendar.current.date(byAdding: .second, value: expiresIn, to: .now) ?? .distantFuture
        UserDefaults.standard.set(tokenExpiryDate, forKey: tokenExpiryDateKey)
        self.tokenExpiryDate = tokenExpiryDate
    }

    private static let formURLEncodeAllowed: CharacterSet = {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return allowed
    }()

    private static func formURLEncoded(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: formURLEncodeAllowed) ?? value
    }

    func urlRequestForToken(
        parameters: [String: String],
        client: OpenIDClient? = nil,
        timeoutInterval: TimeInterval = circleMsTokenTimeout
    ) -> URLRequest {
        let endpoint = URL(string: "\(circleMsAuthEndpoint)/OAuth2/Token")!
        let activeClient = client ?? self.client

        var parameters: [String: String] = parameters
        parameters["client_id"] = activeClient?.id
        parameters["client_secret"] = activeClient?.secret

        var request = URLRequest(
            url: endpoint,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: timeoutInterval
        )
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = parameters
            .map { "\(Self.formURLEncoded($0.key))=\(Self.formURLEncoded($0.value))" }
            .joined(separator: "&")
            .data(using: .utf8)

        return request
    }
}
