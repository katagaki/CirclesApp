import SwiftUI

struct MapEditorSelectionPanel: View {

    let model: MapEditorModel

    var body: some View {
        Text(
            model.selection.isEmpty
                ? "CustomEvents.Editor.SelectHint"
                : "CustomEvents.Editor.Selected.\(model.selection.count)"
        )
            .font(.subheadline)
            .foregroundStyle(.secondary)
        HStack {
            Button(role: .cancel) {
                model.selection = []
                model.mode = .edit
            }
            .buttonStyle(.bordered)
            Spacer()
            Button("Shared.Delete", systemImage: "trash", role: .destructive) { model.deleteSelection() }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(model.selection.isEmpty)
        }
        .buttonBorderShape(.capsule)
    }
}
