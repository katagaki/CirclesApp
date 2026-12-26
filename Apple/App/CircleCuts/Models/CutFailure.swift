import SwiftUI

nonisolated enum CutPackageError: Error {
    case unreadableLayers
}

struct CutFailure {

    enum Operation {
        case save, duplicate, importing, export
    }

    let operation: Operation
    let hasUnreadableLayers: Bool

    init(_ operation: Operation, error: Error) {
        self.operation = operation
        self.hasUnreadableLayers = error is CutPackageError
    }

    var title: LocalizedStringKey {
        switch operation {
        case .save: "Cuts.Projects.SaveFailed"
        case .duplicate: "Cuts.Projects.DuplicateFailed"
        case .importing: "Cuts.Projects.ImportFailed"
        case .export: "Cuts.Export.Failed.Title"
        }
    }

    var message: LocalizedStringKey {
        if hasUnreadableLayers { return "Cuts.Projects.UnreadableLayers.Failure" }
        return operation == .importing ? "Cuts.Projects.ImportFailed.Message" : "Cuts.Projects.StorageFailure"
    }
}
