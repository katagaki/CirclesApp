import Foundation
import RADiUS

extension Authenticator {

    var effectiveOnlineState: OnlineState {
        isOfflineModeActive ? .offline : onlineState
    }

    var offlineModeExpiryDate: Date? {
        UserDefaults.standard.object(forKey: offlineModeExpiryDateKey) as? Date
    }

    var canUseOfflineMode: Bool {
        UserDefaults.standard.bool(forKey: hasAuthenticatedOnceKey) &&
        UserDefaults.standard.bool(forKey: databaseInitializedKey)
    }

    func enterOfflineMode() {
        UserDefaults.standard.set(
            Date.now.addingTimeInterval(offlineModeDuration),
            forKey: offlineModeExpiryDateKey
        )
        isOfflineModeActive = true
        restoreOfflineModeSession()
        isAuthenticating = false
    }

    func restoreOfflineModeSession(
        hasPrefetchedCredentials: Bool = false,
        prefetchedToken: OpenIDToken? = nil,
        prefetchedExpiry: Date? = nil
    ) {
        let storedToken = hasPrefetchedCredentials ? prefetchedToken : loadStoredToken()
        if let storedToken, !storedToken.accessToken.isEmpty {
            token = storedToken
            tokenExpiryDate = prefetchedExpiry ?? (UserDefaults.standard.object(forKey: tokenExpiryDateKey) as? Date) ?? .distantPast
        } else {
            useOfflineAuthenticationToken()
        }
    }

    func exitOfflineMode() {
        UserDefaults.standard.removeObject(forKey: offlineModeExpiryDateKey)
        isOfflineModeActive = false
        if restoreAuthenticationFromKeychainAndDefaults() {
            if onlineState == .online && shouldProactivelyRefresh {
                Task { await refreshAuthenticationToken() }
            }
        } else if let storedToken = loadStoredToken(), !storedToken.refreshToken.isEmpty {
            token = storedToken
            tokenExpiryDate = (UserDefaults.standard.object(forKey: tokenExpiryDateKey) as? Date) ?? .distantPast
            if onlineState == .online {
                Task { await refreshAuthenticationToken() }
            }
        } else {
            isAuthenticating = true
        }
    }

    func enforceOfflineModeExpiry() {
        guard isOfflineModeActive else { return }
        guard let offlineModeExpiryDate, offlineModeExpiryDate > .now else {
            exitOfflineMode()
            return
        }
    }
}
