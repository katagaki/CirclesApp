import Foundation
import Observation

@Observable
@MainActor
final class CutLibrary {

    var items: [CutLibraryItem] = []
    var failure: CutFailure?

    private let fileManager = FileManager.default
    private var deletedIDs = Set<UUID>()
    private var activeSaveTasks: [UUID: Task<Void, Never>] = [:]

    private var directory: URL {
        let root = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("CircleCuts", isDirectory: true)
    }

    private var exportsDirectory: URL {
        fileManager.temporaryDirectory.appendingPathComponent("CutExports", isDirectory: true)
    }

    func item(id: UUID) -> CutLibraryItem? {
        items.first { $0.id == id }
    }

    func reload() {
        try? fileManager.removeItem(at: exportsDirectory)
        let urls = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        items = urls
            .filter { $0.pathExtension == "cut" }
            .compactMap { url in
                guard let meta = try? CutPackageCoder.meta(at: url), !deletedIDs.contains(meta.id) else { return nil }
                return CutLibraryItem(
                    id: meta.id,
                    url: url,
                    circleName: meta.circleName,
                    spaceNumber: meta.spaceNumber.text,
                    canvasSize: meta.template.canvasSize,
                    createdAt: meta.createdAt,
                    updatedAt: meta.updatedAt
                )
            }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func document(for item: CutLibraryItem) async throws -> EditorDocument {
        let url = item.url
        return try await Task.detached {
            try CutPackageCoder.document(at: url)
        }.value
    }

    func save(_ document: EditorDocument, createdAt: Date? = nil) async throws {
        let cutID = document.id
        guard !deletedIDs.contains(cutID) else { return }
        let previousTask = activeSaveTasks[cutID]
        let existing = item(id: cutID)
        let directory = self.directory
        let url = existing?.url ?? directory.appendingPathComponent("\(cutID.uuidString).cut", isDirectory: true)
        let effectiveCreatedAt = createdAt ?? existing?.createdAt ?? Date()

        let task = Task.detached(priority: .utility) {
            await previousTask?.value
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return try CutPackageCoder.write(document: document, to: url, createdAt: effectiveCreatedAt)
        }
        let completion = Task { _ = try? await task.value }
        activeSaveTasks[cutID] = completion
        defer {
            if activeSaveTasks[cutID] == completion { activeSaveTasks[cutID] = nil }
        }

        let meta = try await task.value
        guard !deletedIDs.contains(cutID) else { return }
        if let current = item(id: cutID), current.updatedAt > meta.updatedAt { return }
        let updatedItem = CutLibraryItem(
            id: meta.id,
            url: url,
            circleName: meta.circleName,
            spaceNumber: meta.spaceNumber.text,
            canvasSize: meta.template.canvasSize,
            createdAt: meta.createdAt,
            updatedAt: meta.updatedAt
        )
        if let index = items.firstIndex(where: { $0.id == cutID }) {
            items[index] = updatedItem
        } else {
            items.append(updatedItem)
        }
        items.sort { $0.updatedAt > $1.updatedAt }
    }

    func duplicate(_ item: CutLibraryItem) async throws {
        var document = try await document(for: item)
        document.id = UUID()
        if !document.circleName.isEmpty {
            document.circleName = String(localized: "Cuts.Projects.DuplicateSuffix \(document.circleName)")
        }
        try await save(document, createdAt: Date())
    }

    func exportPackage(id: UUID) async throws -> URL {
        guard let url = item(id: id)?.url else { throw CocoaError(.fileNoSuchFile) }
        let previousTask = activeSaveTasks[id]
        let directory = exportsDirectory
        let task = Task.detached(priority: .userInitiated) {
            await previousTask?.value
            return try CutPackageCoder.exportCopy(of: url, in: directory)
        }
        let completion = Task { _ = try? await task.value }
        activeSaveTasks[id] = completion
        defer {
            if activeSaveTasks[id] == completion { activeSaveTasks[id] = nil }
        }
        return try await task.value
    }

    func delete(_ item: CutLibraryItem) {
        deletedIDs.insert(item.id)
        items.removeAll { $0.id == item.id }
        let pending = activeSaveTasks[item.id]
        let url = item.url
        Task.detached {
            await pending?.value
            try? FileManager.default.removeItem(at: url)
        }
    }

    func importPackage(at sourceURL: URL) async throws {
        let isScoped = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if isScoped { sourceURL.stopAccessingSecurityScopedResource() }
        }
        let (loaded, createdAt) = try await Task.detached {
            let document = try CutPackageCoder.document(at: sourceURL)
            return (document, (try? CutPackageCoder.meta(at: sourceURL))?.createdAt)
        }.value
        var document = loaded
        if item(id: document.id) != nil || deletedIDs.contains(document.id) {
            document.id = UUID()
        }
        try await save(document, createdAt: createdAt ?? Date())
    }
}
