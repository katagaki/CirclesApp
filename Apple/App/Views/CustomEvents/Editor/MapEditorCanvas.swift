import SwiftUI
import UIKit

struct MapEditorCanvas: UIViewRepresentable {

    let model: MapEditorModel
    let bottomInset: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(wrappedValue: true, "Customization.UseDarkModeMaps") private var useDarkModeMaps: Bool

    func makeUIView(context: Context) -> MapEditorCanvasView {
        MapEditorCanvasView(model: model)
    }

    func updateUIView(_ view: MapEditorCanvasView, context: Context) {
        view.update(
            areas: model.areas,
            selection: model.selection,
            mode: model.mode,
            focusToken: model.focusToken,
            bottomInset: bottomInset,
            isInverted: colorScheme == .dark && useDarkModeMaps
        )
    }
}
