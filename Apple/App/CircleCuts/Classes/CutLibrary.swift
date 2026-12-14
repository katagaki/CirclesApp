import Foundation
import Observation

@Observable
@MainActor
final class CutLibrary {

    var items: [CutLibraryItem] = []

    private let fileManager = FileManager.default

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

    @discardableResult
    func create() throws -> UUID {
        let document = EditorDocument()
        try save(document, createdAt: Date())
        return document.id
    }

    func document(for item: CutLibraryItem) async throws -> EditorDocument {
        let url = item.url
        return try await Task.detached {
            try CutPackageCoder.document(at: url)
        }.value
    }

    func save(_ document: EditorDocument, createdAt: Date? = nil) throws {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let existing = item(id: document.id)
        let url = existing?.url ?? directory.appendingPathComponent("\(document.id.uuidString).cut", isDirectory: true)
        let wrapper = try CutPackageCoder.fileWrapper(
            for: document,
            createdAt: createdAt ?? existing?.createdAt ?? Date()
        )
        try wrapper.write(to: url, options: .atomic, originalContentsURL: nil)
        reload()
    }

    func duplicate(_ item: CutLibraryItem) async throws {
        var document = try await document(for: item)
        document.id = UUID()
        if !document.circleName.isEmpty {
            document.circleName = String(localized: "Cuts.Projects.DuplicateSuffix \(document.circleName)")
        }
        try save(document, createdAt: Date())
    }

    func delete(_ item: CutLibraryItem) {
        try? fileManager.removeItem(at: item.url)
        reload()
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
        try save(document, createdAt: createdAt ?? Date())
    }
}
