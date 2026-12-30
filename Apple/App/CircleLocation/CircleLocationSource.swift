import Foundation

enum CircleLocationSource: Hashable {
    case loading
    case needsAccount
    case unavailable
    case event(number: Int, customRevision: Int?)

    @MainActor
    static func current(
        authenticator: Authenticator, customEvents: CustomEventStore, eventNumber: Int, isDataReady: Bool
    ) -> Self {
        guard authenticator.isReady else { return .loading }
        guard !authenticator.isAuthenticating else { return .needsAccount }
        if authenticator.isUsingWithoutAccount {
            guard let event = customEvents.activeEvent, !event.circles.isEmpty else { return .needsAccount }
            guard isDataReady, customEvents.loadedRevision == customEvents.revision else { return .loading }
            guard eventNumber >= 100_000, event.eventNumber == eventNumber else { return .unavailable }
            return .event(number: eventNumber, customRevision: customEvents.loadedRevision)
        }
        guard let token = authenticator.token, !token.accessToken.isEmpty || !token.refreshToken.isEmpty
        else { return .needsAccount }
        guard isDataReady else { return .loading }
        guard (1..<100_000).contains(eventNumber) else { return .unavailable }
        return .event(number: eventNumber, customRevision: nil)
    }
}
