import SwiftUI

struct MapEditorView: View {

    @Environment(\.dismiss) private var dismiss
    @State private var model: MapEditorModel
    @State private var panelHeight: CGFloat = 0
    @State private var isSaving = false
    @State private var isConfirmingDiscard = false

    private let title: String
    private let texts: [TextObservation]
    private let onDone: ([MapArea]) async -> Void

    init(
        title: String,
        image: CGImage,
        areas: [MapArea],
        texts: [TextObservation] = [],
        onDone: @escaping ([MapArea]) async -> Void
    ) {
        _model = State(initialValue: MapEditorModel(image: image, areas: areas))
        self.title = title
        self.texts = texts
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            MapEditorCanvas(model: model, bottomInset: panelHeight)
                .ignoresSafeArea()
                .overlay(alignment: .bottom) {
                    MapEditorPanel(model: model)
                        .frame(maxWidth: 520.0)
                        .padding(.horizontal, 12.0)
                        .padding(.bottom, 8.0)
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.size.height + proxy.safeAreaInsets.bottom
                        } action: { panelHeight = $0 }
                }
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel) {
                            model.commitDraft()
                            if model.canUndo {
                                isConfirmingDiscard = true
                            } else {
                                dismiss()
                            }
                        }
                        .confirmationDialog(
                            "CustomEvents.Editor.Discard.Title",
                            isPresented: $isConfirmingDiscard,
                            titleVisibility: .visible
                        ) {
                            Button("CustomEvents.Editor.Discard", role: .destructive) { dismiss() }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("CustomEvents.Editor.Undo", systemImage: "arrow.uturn.backward") { model.undo() }
                            .disabled(!model.canUndo)
                    }
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .confirm) {
                            model.commitDraft()
                            isSaving = true
                            Task {
                                await onDone(model.areas)
                                dismiss()
                            }
                        }
                    }
                }
                .disabled(isSaving)
        }
        .task { await model.loadText(texts) }
    }
}
