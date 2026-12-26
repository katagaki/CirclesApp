import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct CustomEventSheetsModifier: ViewModifier {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Unifier.self) var unifier

    let isFromPanel: Bool

    @State private var selectedPhotoItems: [PhotosPickerItem] = []

    var isOwner: Bool {
        unifier.presentsMyComiketFromPanel == isFromPanel
    }

    var isStorageAlertPresented: Binding<Bool> {
        Binding(
            get: {
                isOwner && customEvents.storageFailure != nil
                    && unifier.pendingMapImportSource == nil && unifier.addCircleRequest == nil
            },
            set: { if !$0 { customEvents.storageFailure = nil } }
        )
    }

    func body(content: Content) -> some View {
        content
            .fileImporter(
                isPresented: Binding(
                    get: { isOwner && unifier.isMapFileImporterPresenting },
                    set: { if !$0 { unifier.isMapFileImporterPresenting = false } }
                ),
                allowedContentTypes: [.pdf, .image, .circlesMap],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    unifier.openMapFile(url)
                }
            }
            .photosPicker(
                isPresented: Binding(
                    get: { isOwner && unifier.isMapPhotoPickerPresenting },
                    set: { if !$0 { unifier.isMapPhotoPickerPresenting = false } }
                ),
                selection: $selectedPhotoItems,
                maxSelectionCount: 12,
                matching: .images
            )
            .onChange(of: selectedPhotoItems) { _, items in
                guard !items.isEmpty else { return }
                let captured = items
                selectedPhotoItems = []
                Task {
                    var loaded: [Data] = []
                    for item in captured {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            loaded.append(data)
                        }
                    }
                    if !loaded.isEmpty {
                        unifier.pendingMapImportSource = .images(loaded)
                    }
                }
            }
            .sheet(item: Binding(
                get: { isOwner ? unifier.pendingMapImportSource : nil },
                set: { if $0 == nil { unifier.pendingMapImportSource = nil } }
            )) { source in
                MapImportSheet(source: source)
            }
            .sheet(item: Binding(
                get: { isOwner ? unifier.addCircleRequest : nil },
                set: { if $0 == nil { unifier.addCircleRequest = nil } }
            )) { request in
                AddCircleSheet(request: request)
            }
            .fullScreenCover(item: Binding(
                get: { isOwner ? unifier.mapEditRequest : nil },
                set: { if $0 == nil { unifier.mapEditRequest = nil } }
            )) { request in
                SavedMapEditorView(request: request)
            }
            .alert(
                "CustomEvents.Import.AccuracyAlert.Title",
                isPresented: Binding(
                    get: { isOwner && unifier.pendingMapImportPicker != nil },
                    set: { if !$0 { unifier.pendingMapImportPicker = nil } }
                )
            ) {
                Button("Shared.Cancel", role: .cancel) {
                    unifier.pendingMapImportPicker = nil
                }
                Button("CustomEvents.Import.AccuracyAlert.Continue") {
                    let picker = unifier.pendingMapImportPicker
                    unifier.pendingMapImportPicker = nil
                    switch picker {
                    case .file:
                        unifier.isMapFileImporterPresenting = true
                    case .photos:
                        unifier.isMapPhotoPickerPresenting = true
                    case nil:
                        break
                    }
                }
            } message: {
                Text("CustomEvents.Import.AccuracyAlert.Message")
            }
            .alert(
                "CustomEvents.VisualSearch.NoMap.Title",
                isPresented: Binding(
                    get: { isOwner && unifier.isCustomMapRequiredAlertPresented },
                    set: { if !$0 { unifier.isCustomMapRequiredAlertPresented = false } }
                )
            ) {
                Button("CustomEvents.Import.File") {
                    if !authenticator.isUsingWithoutAccount {
                        authenticator.enterWithoutAccount()
                    }
                    Task {
                        try? await Task.sleep(for: .milliseconds(250))
                        unifier.pendingMapImportPicker = .file
                    }
                }
                Button("CustomEvents.Import.Photos") {
                    if !authenticator.isUsingWithoutAccount {
                        authenticator.enterWithoutAccount()
                    }
                    Task {
                        try? await Task.sleep(for: .milliseconds(250))
                        unifier.pendingMapImportPicker = .photos
                    }
                }
                Button("Shared.Cancel", role: .cancel) { }
            } message: {
                Text("CustomEvents.VisualSearch.NoMap.Message")
            }
            .alert(
                customEvents.storageFailure == .notSaved
                    ? "CustomEvents.Storage.NotSaved.Title" : "CustomEvents.Storage.Unreadable.Title",
                isPresented: isStorageAlertPresented,
                presenting: customEvents.storageFailure
            ) { _ in
                Button(role: .close) { }
            } message: { failure in
                switch failure {
                case .unreadable: Text("CustomEvents.Storage.Unreadable.Message")
                case .notSaved: Text("CustomEvents.Storage.NotSaved.Message")
                }
            }
    }
}

extension View {
    func customEventSheets(isFromPanel: Bool) -> some View {
        modifier(CustomEventSheetsModifier(isFromPanel: isFromPanel))
    }
}
