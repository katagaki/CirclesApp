import SwiftUI

struct CircleCutEditorScreen: View {

    let cutID: UUID

    @Environment(CutLibrary.self) private var library

    @State private var loadFailed = false
    @State private var showsUnreadableLayersAlert = false
    @State private var editor: EditorState?
    @State private var savedRevision: Int = 0

    var body: some View {
        Group {
            if let editor {
                EditorView(editor: editor)
                    .navigationTitle(
                        editor.document.circleName.isEmpty
                        ? String(localized: "Cuts.Projects.Untitled")
                        : editor.document.circleName
                    )
            } else if loadFailed {
                ContentUnavailableView("Cuts.Projects.LoadFailed", systemImage: "doc.badge.ellipsis")
            } else {
                ProgressView()
            }
        }
        .task {
            await load()
        }
        .task(id: editor?.documentRevision) {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            save()
        }
        .onDisappear {
            save()
        }
        .alert("Cuts.Projects.UnreadableLayers.Title", isPresented: $showsUnreadableLayersAlert) {
            Button(role: .close) {}
        } message: {
            Text("Cuts.Projects.UnreadableLayers.Message")
        }
    }

    private func load() async {
        guard editor == nil else { return }
        let document: EditorDocument
        if let item = library.item(id: cutID) {
            guard let loaded = try? await library.document(for: item) else {
                loadFailed = true
                return
            }
            document = loaded
        } else {
            var newDocument = EditorDocument()
            newDocument.id = cutID
            document = newDocument
        }
        let state = EditorState()
        state.document = document
        state.documentRevision = 0
        editor = state
        showsUnreadableLayersAlert = document.hasUnreadableLayers
    }

    private func save() {
        guard let editor, !editor.document.hasUnreadableLayers,
              editor.documentRevision != savedRevision else { return }
        let previousRevision = savedRevision
        let revision = editor.documentRevision
        savedRevision = revision
        let document = editor.document
        Task {
            do {
                try await library.save(document)
            } catch {
                if savedRevision == revision { savedRevision = previousRevision }
                library.failure = CutFailure(.save, error: error)
            }
        }
    }
}
