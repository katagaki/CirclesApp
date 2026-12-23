import ORBiT
import SwiftUI

struct SharedMapImportSheet: View {

    @Environment(\.dismiss) var dismiss
    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(SharedBuysSession.self) var sharedBuys
    @Environment(Unifier.self) var unifier

    let request: SharedMapImportRequest

    @State private var package: SharedMapPackage?
    @State private var existingEvent: CustomEvent?
    @State private var replacedEventID: UUID?
    @State private var errorMessage: String?
    @State private var isSaving: Bool = false

    var body: some View {
        NavigationStack {
            Group {
                if let errorMessage {
                    ContentUnavailableView(
                        "CustomEvents.Import.Failed",
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage)
                    )
                } else if let package {
                    Form {
                        if let existingEvent {
                            SharedMapDestinationSection(
                                package: package,
                                existingEvent: existingEvent,
                                replacedEventID: $replacedEventID
                            )
                        }
                        SharedMapContentsSection(package: package)
                        if !authenticator.isUsingWithoutAccount, !authenticator.isAuthenticating {
                            Section { } footer: {
                                Text("CustomEvents.Shared.AccountFooter")
                            }
                        }
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("CustomEvents.Import.Title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) {
                        dismiss()
                    }
                    .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button(role: .confirm) {
                            Task { await performImport() }
                        }
                        .disabled(package == nil)
                    }
                }
            }
        }
        .interactiveDismissDisabled(isSaving)
        .task {
            await load()
        }
    }

    func load() async {
        guard package == nil, errorMessage == nil else { return }
        do {
            let package = try await readPackage()
            existingEvent = customEvents.event(sharedAs: package.shareID)
            replacedEventID = existingEvent?.id
            self.package = package
        } catch {
            errorMessage = SharedMapError(error).localizedDescription
        }
    }

    func readPackage() async throws -> SharedMapPackage {
        switch request.source {
        case .file(let url):
            defer { url.discardInboxCopy() }
            return try await SharedMapPackage.read(from: url)
        case .link(let address):
            let file = try await sharedBuys.mapLinkRelay().download(address)
            let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).circlesmap")
            defer { try? FileManager.default.removeItem(at: url) }
            try file.write(to: url)
            return try await SharedMapPackage.read(from: url)
        }
    }

    func performImport() async {
        guard let package else { return }
        isSaving = true
        do {
            try await customEvents.importSharedMap(package, replacing: replacedEventID)
        } catch {
            errorMessage = error.localizedDescription
            self.package = nil
            isSaving = false
            return
        }
        dismiss()
        guard !authenticator.isUsingWithoutAccount else { return }
        unifier.sheetPath = []
        try? await Task.sleep(for: .seconds(0.4))
        sharedBuys.isGuest = false
        authenticator.enterWithoutAccount()
    }
}

private extension URL {

    func discardInboxCopy() {
        let inbox = URL.documentsDirectory.appending(path: "Inbox").resolvingSymlinksInPath()
        guard deletingLastPathComponent().resolvingSymlinksInPath().path() == inbox.path() else { return }
        try? FileManager.default.removeItem(at: self)
    }
}
