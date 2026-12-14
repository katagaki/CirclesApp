import Foundation
import Observation

@Observable
@MainActor
final class CutLibrary {

    var items: [CutLibraryItem] = []

    private let fileManager = FileManager.default
    private var activeSaveTasks: [UUID: Task<Void, Never>] = [:]

    private var directory: URL {
        let root = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("CircleCuts", isDirectory: true)
    }

    func item(id: UUID) -> CutLibraryItem? {
        items.first { $0.id == id }
    }

    func reload() {
        let urls = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        items = urls
            .filter { $0.pathExtension == "cut" }
            .compactMap { url in
                guard let meta = try? CutPackageCoder.meta(at: url) else { return nil }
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
        activeSaveTasks[cutID] = Task { _ = try? await task.value }

        let meta = try await task.value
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

    func delete(_ item: CutLibraryItem) {
        try? fileManager.removeItem(at: item.url)
        items.removeAll { $0.id == item.id }
    }

    func importPackage(at sourceURL: URL) async throws {
        let isScoped = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if isScoped { sourceURL.stopAccessingSecurityScopedResource() }
        }
        var document = try await Task.detached {
            try CutPackageCoder.document(at: sourceURL)
        }.value
        let createdAt = (try? CutPackageCoder.meta(at: sourceURL))?.createdAt
        if item(id: document.id) != nil {
            document.id = UUID()
        }
        try await save(document, createdAt: createdAt ?? Date())
    }
}
