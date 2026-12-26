import SwiftUI
import UniformTypeIdentifiers

struct CircleCutsView: View {

    @Environment(\.dismiss) private var dismiss

    @State private var library = CutLibrary()
    @State private var path: [UUID] = []
    @State private var isImporting: Bool = false
    @State private var pendingDelete: CutLibraryItem?

    private let columns = [GridItem(.adaptive(minimum: 150.0, maximum: 220.0), spacing: 16.0)]

    var body: some View {
        NavigationStack(path: $path) {
            content
                .background(Color(uiColor: .systemGroupedBackground))
                .navigationTitle("Cuts.Projects.Title")
                .toolbarTitleDisplayMode(.inlineLarge)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cuts.Projects.Import", systemImage: "square.and.arrow.down") {
                            isImporting = true
                        }
                    }
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(role: .confirm) { dismiss() }
                    }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        Button("Cuts.Projects.NewProject", systemImage: "plus") {
                            createCut()
                        }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.circle)
                    }
                }
                .navigationDestination(for: UUID.self) { id in
                    CircleCutEditorScreen(cutID: id)
                }
        }
        .environment(library)
        .task {
            library.reload()
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.circleCut]) { result in
            Task {
                do {
                    try await library.importPackage(at: result.get())
                } catch let error as CocoaError where error.code == .userCancelled {
                } catch {
                    library.failure = CutFailure(.importing, error: error)
                }
            }
        }
        .cutFailureAlert($library.failure)
        .confirmationDialog(
            "Cuts.Projects.DeleteConfirmation",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { item in
            Button("Cuts.Common.Delete", role: .destructive) {
                library.delete(item)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if library.items.isEmpty {
            ContentUnavailableView(
                "Cuts.Projects.Empty",
                image: "CircleCut",
                description: Text("Cuts.Projects.EmptyDescription")
            )
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 20.0) {
                    ForEach(library.items) { item in
                        NavigationLink(value: item.id) {
                            CircleCutCard(item: item)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Cuts.Projects.Duplicate", systemImage: "plus.square.on.square") {
                                Task {
                                    do {
                                        try await library.duplicate(item)
                                    } catch {
                                        library.failure = CutFailure(.duplicate, error: error)
                                    }
                                }
                            }
                            Button("Cuts.Export.CutFile", systemImage: "square.and.arrow.up") {
                                Task {
                                    do {
                                        CutShareSheet.present(try await library.exportPackage(id: item.id))
                                    } catch {
                                        library.failure = CutFailure(.export, error: error)
                                    }
                                }
                            }
                            Section {
                                Button("Cuts.Common.Delete", systemImage: "trash", role: .destructive) {
                                    pendingDelete = item
                                }
                            }
                        }
                    }
                }
                .padding(16.0)
            }
        }
    }

    private func createCut() {
        path.append(UUID())
    }
}
