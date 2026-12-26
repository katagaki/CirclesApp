import SwiftUI

struct MapImportKindPicker: View {

    @Binding var page: MapImportDraftPage

    var body: some View {
        Picker("CustomEvents.Import.MapKind", selection: Binding {
            page.kind
        } set: { kind in
            Task { await select(kind) }
        }) {
            Text("CustomEvents.Import.MapKind.Doujin").tag(MapKind.doujin)
            Text("CustomEvents.Import.MapKind.General").tag(MapKind.general)
        }
        .disabled(page.isDetecting)
    }

    private func select(_ kind: MapKind) async {
        guard kind != page.kind, !page.isDetecting else { return }
        if page.show(kind) { return }
        page.isDetecting = true
        if let reading = await MapImportDraftPage.Reading.detect(page.source, as: kind) {
            page.show(reading, as: kind)
        }
        page.isDetecting = false
    }
}
