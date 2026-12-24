import ORBiT
import PhotosUI
import SwiftUI

struct GalleryImportSheet: View {

    @Environment(\.dismiss) var dismiss
    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(SharedBuysSession.self) var sharedBuys
    @Environment(Unifier.self) var unifier

    let id: String

    @State private var manifest: SharedMapManifest?
    @State private var images: [Int: Data] = [:]
    @State private var package: SharedMapPackage?
    @State private var existingEvent: CustomEvent?
    @State private var replacedEventID: UUID?
    @State private var loadingError: String?
    @State private var hasNoMatch: Bool = false
    @State private var isMatching: Bool = false
    @State private var isSaving: Bool = false
    @State private var isChoosingFiles: Bool = false
    @State private var selectedPhotos: [PhotosPickerItem] = []

    var missingMaps: [SharedMapManifest.Map] {
        manifest?.maps.filter { images[$0.id] == nil } ?? []
    }

    var canImport: Bool {
        package != nil && !isMatching && (replacedEventID == nil || missingMaps.isEmpty)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let loadingError {
                    ContentUnavailableView(
                        "CustomEvents.Import.Failed",
                        systemImage: "exclamationmark.triangle",
                        description: Text(loadingError)
                    )
                } else if let manifest {
                    Form {
                        if let package {
                            if let existingEvent {
                                SharedMapDestinationSection(
                                    package: package,
                                    existingEvent: existingEvent,
                                    replacedEventID: $replacedEventID
                                )
                            }
                            SharedMapContentsSection(package: package)
                        }
                        if !missingMaps.isEmpty {
                            GalleryOfficialMapSection(
                                title: package == nil ? manifest.name : nil,
                                maps: missingMaps,
                                source: manifest.source.flatMap(URL.init(string:)),
                                hasNoMatch: hasNoMatch,
                                isMatching: isMatching,
                                isChoosingFiles: $isChoosingFiles,
                                selectedPhotos: $selectedPhotos
                            )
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
                        .disabled(!canImport)
                    }
                }
            }
        }
        .interactiveDismissDisabled(isSaving || isMatching)
        .fileImporter(
            isPresented: $isChoosingFiles, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true
        ) { result in
            guard case .success(let urls) = result else { return }
            Task { await match(urls.map { .file($0) }) }
        }
        .onChange(of: selectedPhotos) { _, items in
            guard !items.isEmpty else { return }
            selectedPhotos = []
            Task {
                var photos: [GalleryMapMatcher.Source] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self) { photos.append(.image(data)) }
                }
                await match(photos)
            }
        }
        .task {
            await load()
        }
    }

    func load() async {
        guard manifest == nil, loadingError == nil else { return }
        do {
            let data = try await sharedBuys.mapGalleryRelay().map(id: id)
            guard let manifest = try? JSONDecoder().decode(SharedMapManifest.self, from: data) else {
                throw SharedMapError.unreadable
            }
            guard manifest.version <= SharedMapManifest.currentVersion else { throw SharedMapError.newerVersion }
            self.manifest = manifest
            existingEvent = customEvents.event(sharedAs: manifest.id)
            replacedEventID = existingEvent?.id
            if let existingEvent {
                await match(existingEvent.maps.map {
                    .file(customEvents.mapImagesURL.appending(path: "\($0.filename).png"))
                })
                hasNoMatch = false
            }
        } catch {
            loadingError = SharedMapError(error).localizedDescription
        }
    }

    func match(_ sources: [GalleryMapMatcher.Source]) async {
        guard var manifest, !sources.isEmpty else { return }
        isMatching = true
        defer { isMatching = false }
        let matches = await GalleryMapMatcher(maps: missingMaps).match(sources)
        hasNoMatch = matches.isEmpty
        guard !matches.isEmpty else { return }
        images.merge(matches) { $1 }
        manifest.maps = manifest.maps.filter { images[$0.id] != nil }.map { map in
            var map = map
            map.image = String(map.id)
            return map
        }
        do {
            package = try SharedMapPackage(manifest: manifest) { path, _ in
                guard let image = Int(path).flatMap({ images[$0] }) else { throw SharedMapError.unreadable }
                return image
            }
        } catch {
            loadingError = SharedMapError(error).localizedDescription
        }
    }

    func performImport() async {
        guard let package else { return }
        isSaving = true
        do {
            try await customEvents.importSharedMap(package, replacing: replacedEventID)
        } catch {
            loadingError = error.localizedDescription
            isSaving = false
            return
        }
        dismiss()
        await unifier.showCustomEvents(authenticator: authenticator, sharedBuys: sharedBuys)
    }
}
