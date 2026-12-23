import Foundation
import ORBiT

enum SharedMapError: LocalizedError {
    case unreadable
    case newerVersion
    case couldNotWrite
    case linkNotFound
    case linkTooLarge
    case linkUnsupported
    case linkUnavailable

    init(_ error: any Error) {
        self = switch error {
        case let error as SharedMapError: error
        case MapLinkError.notFound: .linkNotFound
        case MapLinkError.tooLarge: .linkTooLarge
        case MapLinkError.unsupportedDevice: .linkUnsupported
        case MapLinkError.unavailable: .linkUnavailable
        default: .unreadable
        }
    }

    var errorDescription: String? {
        switch self {
        case .unreadable: String(localized: "CustomEvents.Shared.Error.Unreadable")
        case .newerVersion: String(localized: "CustomEvents.Shared.Error.NewerVersion")
        case .couldNotWrite: String(localized: "CustomEvents.Share.Error")
        case .linkNotFound: String(localized: "CustomEvents.Share.Link.Error.NotFound")
        case .linkTooLarge: String(localized: "CustomEvents.Share.Link.Error.TooLarge")
        case .linkUnsupported: String(localized: "CustomEvents.Share.Link.Error.Unsupported")
        case .linkUnavailable: String(localized: "CustomEvents.Share.Link.Error.Unavailable")
        }
    }
}
