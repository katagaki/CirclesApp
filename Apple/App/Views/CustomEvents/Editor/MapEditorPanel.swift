import SwiftUI

struct MapEditorPanel: View {

    let model: MapEditorModel

    var body: some View {
        VStack(spacing: 12.0) {
            if model.mode == .select {
                MapEditorSelectionPanel(model: model)
            } else if let area = model.selected {
                MapEditorSpacePanel(model: model, area: area)
                    .id(area.id)
            } else {
                MapEditorOverviewPanel(model: model)
            }
        }
        .padding(16.0)
        .glassEffect(.regular, in: .rect(cornerRadius: 28.0))
    }
}
