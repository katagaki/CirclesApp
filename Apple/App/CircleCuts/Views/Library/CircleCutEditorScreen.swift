import SwiftUI

struct CircleCutEditorScreen: View {

    let cutID: UUID

    @Environment(CutLibrary.self) private var library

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
    }

    private func load() async {
        guard editor == nil, let item = library.item(id: cutID),
              let document = try? await library.document(for: item) else { return }
        let state = EditorState()
        state.document = document
        state.documentRevision = 0
        editor = state
    }

    private func save() {
        guard let editor, editor.documentRevision != savedRevision else { return }
        savedRevision = editor.documentRevision
        try? library.save(editor.document)
    }
}
