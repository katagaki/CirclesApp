import Foundation

enum SharedMapError: LocalizedError {
    case unreadable
    case newerVersion
    case couldNotWrite

    var errorDescription: String? {
        switch self {
        case .unreadable: String(localized: "CustomEvents.Shared.Error.Unreadable")
        case .newerVersion: String(localized: "CustomEvents.Shared.Error.NewerVersion")
        case .couldNotWrite: String(localized: "CustomEvents.Share.Error")
        }
    }
}
