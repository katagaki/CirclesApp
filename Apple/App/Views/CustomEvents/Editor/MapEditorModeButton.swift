import SwiftUI

struct MapEditorModeButton: View {

    let title: LocalizedStringKey
    let systemImage: String
    let mode: MapEditorModel.Mode
    let model: MapEditorModel

    var body: some View {
        Button(title, systemImage: systemImage) {
            model.selection = []
            model.mode = model.mode == mode ? .edit : mode
        }
        .buttonStyle(.bordered)
        .tint(model.mode == mode ? .accentColor : .primary)
    }
}
