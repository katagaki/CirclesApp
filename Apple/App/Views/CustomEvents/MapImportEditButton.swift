import SwiftUI

struct MapImportEditButton: View {

    @Binding var page: MapImportDraftPage
    @State private var isEditing = false

    var body: some View {
        Button("CustomEvents.Editor.Title", systemImage: "square.and.pencil") {
            isEditing = true
        }
        .fullScreenCover(isPresented: $isEditing) {
            MapEditorView(
                title: page.hallName,
                image: page.cgImage,
                areas: page.detection.cells.map { MapArea(cell: $0) },
                texts: page.detection.textObservations.filter { $0.source != .mlClassifier }
            ) { areas in
                page.detection.cells = areas.enumerated().map { $0.element.cell(id: $0.offset) }
            }
        }
    }
}
