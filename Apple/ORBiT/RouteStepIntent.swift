#if os(iOS) && !targetEnvironment(macCatalyst)
import AppIntents

public struct RouteStepIntent: LiveActivityIntent {

    public static let title: LocalizedStringResource = "Route Step"
    public static let isDiscoverable: Bool = false
    public static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @Parameter(title: "Forward")
    public var isForward: Bool

    public init() {
        isForward = true
    }

    public init(isForward: Bool) {
        self.isForward = isForward
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        if RouteIntentBridge.handler?(isForward) == true {
            try await continueInForeground(alwaysConfirm: false)
        }
        return .result()
    }
}

/// The visitor is done at this stop: marks the circle visited and moves on.
public struct RouteVisitedIntent: LiveActivityIntent {

    public static let title: LocalizedStringResource = "Route Visited"
    public static let isDiscoverable: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        RouteIntentBridge.visitedHandler?()
        return .result()
    }
}

/// The way ahead is closed. The app seals that aisle off and plans a detour.
public struct RouteBlockedIntent: LiveActivityIntent {

    public static let title: LocalizedStringResource = "Route Blocked"
    public static let isDiscoverable: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        RouteIntentBridge.blockedHandler?()
        return .result()
    }
}

@MainActor
public enum RouteIntentBridge {
    public static var handler: ((Bool) -> Bool)?
    public static var visitedHandler: (() -> Void)?
    public static var blockedHandler: (() -> Void)?
}

public struct ORBiTAppIntents: AppIntentsPackage {}
#endif
