import SwiftUI
import Observation

@Observable
@MainActor
final class EditorState {

    var document: EditorDocument = EditorDocument() {
        didSet { documentRevision += 1 }
    }

    enum Panel {
        case template, settings, export, layers, selection
    }

    var panel: Panel? {
        didSet {
            if panel != .selection { selection = nil }
        }
    }

    private enum Selection {
        case image(UUID), text(UUID), shape(UUID)
    }

    private var selection: Selection? {
        didSet {
            if selection != nil {
                panel = .selection
            } else if panel == .selection {
                panel = nil
            }
        }
    }

    var selectedImageID: UUID? {
        get {
            if case .image(let id) = selection { return id }
            return nil
        }
        set {
            if let newValue { selection = .image(newValue) }
            else if selectedImageID != nil { selection = nil }
        }
    }

    var selectedTextID: UUID? {
        get {
            if case .text(let id) = selection { return id }
            return nil
        }
        set {
            if let newValue { selection = .text(newValue) }
            else if selectedTextID != nil { selection = nil }
        }
    }

    var selectedShapeID: UUID? {
        get {
            if case .shape(let id) = selection { return id }
            return nil
        }
        set {
            if let newValue { selection = .shape(newValue) }
            else if selectedShapeID != nil { selection = nil }
        }
    }

    func toggle(_ target: Panel) {
        panel = panel == target ? nil : target
    }

    var showSquiggleEditor: Bool = false

    var documentRevision: Int = 0

    var bleedOption: BleedOption {
        get { document.bleedOption }
        set { document.bleedOption = newValue }
    }

    var spaceNumber: SpaceNumberInfo {
        get { document.spaceNumber }
        set { document.spaceNumber = newValue }
    }

    func setBackgroundColor(_ color: Color) {
        document.backgroundColor = CodableColor(color: color)
    }

    func removeBackgroundColor() {
        document.backgroundColor = nil
    }

    func setBackgroundImage(_ image: UIImage) async {
        let encoded = await Task.detached(priority: .userInitiated) { image.pngData() }.value
        guard let data = encoded, !Task.isCancelled else { return }
        document.backgroundImage = ImageElement(imageData: data, isBackground: true)
    }

    func removeBackgroundImage() {
        document.backgroundImage = nil
    }

    func addOverlayImage(_ image: UIImage) async {
        let encoded = await Task.detached(priority: .userInitiated) { image.pngData() }.value
        guard let data = encoded, !Task.isCancelled else { return }
        let element = ImageElement(imageData: data, isBackground: false)
        document.layers.append(.image(element))
        selectedImageID = element.id
        selectedTextID = nil
        selectedShapeID = nil
    }

    func addTextElement() -> UUID {
        var element = TextElement()
        element.content = String(localized: "Cuts.DefaultText.Content")
        element.position = CGPoint(x: 0.5, y: 0.5)
        document.layers.append(.text(element))
        selectedTextID = element.id
        selectedImageID = nil
        selectedShapeID = nil
        return element.id
    }

    func addShapeElement(_ kind: ShapeKind) -> UUID {
        let canvas = document.template.canvasSize
        let sideInPoints: CGFloat = min(canvas.width, canvas.height) * 0.2
        let normalizedW = sideInPoints / canvas.width
        let normalizedH = sideInPoints / canvas.height
        var element = ShapeElement(shapeKind: kind)
        element.size = CGSize(width: normalizedW, height: normalizedH)
        document.layers.append(.shape(element))
        selectedShapeID = element.id
        selectedImageID = nil
        selectedTextID = nil
        return element.id
    }

    func removeLayer(id: UUID) {
        document.layers.removeAll { $0.id == id }
        if selectedImageID == id { selectedImageID = nil }
        if selectedTextID == id { selectedTextID = nil }
        if selectedShapeID == id { selectedShapeID = nil }
    }

    func renameLayer(id: UUID, name: String) {
        guard let index = document.layers.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let newName: String? = trimmed.isEmpty ? nil : trimmed
        switch document.layers[index] {
        case .image(var img):
            img.customName = newName
            document.layers[index] = .image(img)
        case .text(var txt):
            txt.customName = newName
            document.layers[index] = .text(txt)
        case .shape(var shp):
            shp.customName = newName
            document.layers[index] = .shape(shp)
        }
    }

    var selectedLayerLabel: String {
        let id = selectedTextID ?? selectedShapeID ?? selectedImageID
        guard let id, let layer = document.layers.first(where: { $0.id == id }) else { return "" }
        return layer.label
    }

    func selectLayer(id: UUID) {
        guard let layer = document.layers.first(where: { $0.id == id }) else { return }
        selectedImageID = nil
        selectedTextID = nil
        selectedShapeID = nil
        switch layer {
        case .image:
            selectedImageID = id
        case .text:
            selectedTextID = id
        case .shape:
            selectedShapeID = id
        }
    }

    func moveLayers(from source: IndexSet, to destination: Int) {
        document.layers.move(fromOffsets: source, toOffset: destination)
    }
}
