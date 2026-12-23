import SwiftUI

struct MapEditorOverviewPanel: View {

    let model: MapEditorModel

    var body: some View {
        if model.mode == .add {
            Text("CustomEvents.Editor.AddHint")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            HStack {
                Text("CustomEvents.Editor.Count.\(model.areas.count)")
                    .font(.headline)
                Spacer()
                if model.checkCount > 0 {
                    Text("CustomEvents.Editor.ToCheck.\(model.checkCount)")
                        .foregroundStyle(.orange)
                }
            }
            .monospacedDigit()
        }
        HStack(spacing: 8.0) {
            MapEditorModeButton(
                title: "CustomEvents.Editor.Select", systemImage: "rectangle.dashed", mode: .select, model: model
            )
            MapEditorModeButton(title: "CustomEvents.Editor.Add", systemImage: "plus", mode: .add, model: model)
            Spacer()
            if model.checkCount > 0, model.mode == .edit {
                Button("CustomEvents.Editor.Check") { model.startChecking() }
                    .lineLimit(1)
                    .buttonStyle(.borderedProminent)
            }
        }
        .buttonBorderShape(.capsule)
    }
}
