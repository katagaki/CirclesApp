import CoreGraphics
import Observation
import SwiftUI

@Observable
@MainActor
final class MapEditorModel {

    enum Mode {
        case edit, select, add
    }

    let image: CGImage
    private(set) var areas: [MapArea]
    private(set) var focusToken = 0
    private(set) var isTyping = false
    private var history: [[MapArea]] = []
    private var textIndex: MapTextIndex?
    @ObservationIgnored private var draft: (id: UUID, code: String, name: String)?

    var mode: Mode = .edit
    var selection: Set<UUID> = []

    init(image: CGImage, areas: [MapArea]) {
        self.image = image
        self.areas = areas
    }

    var checkCount: Int { areas.count(where: \.needsCheck) }
    var canUndo: Bool { !history.isEmpty }

    var selected: MapArea? {
        guard selection.count == 1, let id = selection.first else { return nil }
        return areas.first { $0.id == id }
    }

    var suggestions: [String] {
        guard let selected, let textIndex else { return [] }
        return textIndex.suggestions(for: selected.rect, code: selected.code, current: selected.name)
    }

    func loadText(_ known: [TextObservation]) async {
        guard textIndex == nil else { return }
        let image = image
        let rects = areas.map(\.rect)
        textIndex = await Task.detached(priority: .userInitiated) {
            let read = MapTextReader.read(image).filter { line in
                let core = line.rect.insetBy(dx: line.rect.width * 0.1, dy: line.rect.height * 0.3)
                return !known.contains { $0.rect.intersects(core) }
            }
            return MapTextIndex(texts: known + read, areas: rects)
        }.value
    }

    func name(forCode code: String) -> String {
        let names = textIndex?.listed(code) ?? []
        return names.count == 1 ? names[0] : ""
    }

    func isDuplicate(_ code: String, of area: MapArea) -> Bool {
        var edited = area
        edited.code = code
        guard !code.isEmpty, let target = edited.identifier else { return false }
        return areas.contains { other in
            guard other.id != area.id, let identifier = other.identifier else { return false }
            return identifier == target
        }
    }

    func tap(_ point: CGPoint, tolerance: CGFloat) {
        isTyping = false
        if mode == .add {
            let size = typicalSize(near: point)
            add(CGRect(origin: point, size: .zero).insetBy(dx: -size.width / 2, dy: -size.height / 2))
            return
        }
        let hit = areas.filter { $0.rect.contains(point) }.min { $0.rect.area < $1.rect.area }
            ?? areas.filter { $0.rect.distance(to: point) < tolerance }
                .min { $0.rect.distance(to: point) < $1.rect.distance(to: point) }
        if mode == .select {
            if let hit { selection.formSymmetricDifference([hit.id]) }
        } else {
            selection = hit.map { [$0.id] } ?? []
        }
    }

    func drag(_ rect: CGRect) {
        if mode == .select {
            selection.formUnion(areas.filter { rect.contains($0.rect.center) }.map(\.id))
        } else if mode == .add {
            add(rect)
        }
    }

    func resize(to rect: CGRect) {
        let rect = rect.intersection(bounds)
        guard let id = selected?.id, rect.width >= 6, rect.height >= 6,
              let index = areas.firstIndex(where: { $0.id == id }) else { return }
        record()
        areas[index].rect = rect
    }

    func setDraft(id: UUID, code: String, name: String) {
        draft = (id, code, name)
    }

    func commitDraft() {
        guard let draft else { return }
        setText(id: draft.id, code: draft.code, name: draft.name)
    }

    func setText(id: UUID, code: String, name: String) {
        draft = nil
        guard let index = areas.firstIndex(where: { $0.id == id }),
              areas[index].code != code || areas[index].name != name else { return }
        record()
        areas[index].code = code
        areas[index].name = name
        areas[index].isChecked = true
    }

    func deleteSelection() {
        record()
        areas.removeAll { selection.contains($0.id) }
        selection = []
        mode = .edit
    }

    func deleteAndContinue() {
        isTyping = false
        guard let current = selected else { return }
        record()
        areas.removeAll { $0.id == current.id }
        selectNext(after: current.rect)
    }

    func confirmAndContinue(typing: Bool = false) {
        isTyping = typing
        guard let current = selected else { return }
        if let index = areas.firstIndex(where: { $0.id == current.id }) { areas[index].isChecked = true }
        selectNext(after: current.rect)
    }

    func startChecking() {
        isTyping = false
        mode = .edit
        selectNext(after: .zero)
    }

    func undo() {
        guard let last = history.popLast() else { return }
        areas = last
        selection.formIntersection(last.map(\.id))
    }

    private var bounds: CGRect { CGRect(x: 0, y: 0, width: image.width, height: image.height) }

    private func add(_ rect: CGRect) {
        let rect = rect.intersection(bounds)
        guard rect.width >= 6, rect.height >= 6 else { return }
        record()
        let inner = areas.map(\.rect).filter { rect.contains($0.center) }
        let text = textIndex?.read(rect, inner: inner) ?? ("", "")
        let layout = nearest(to: rect.center).first?.layoutTypeRaw ?? 0
        let new = MapArea(rect: rect, code: text.0, name: text.1, layoutTypeRaw: layout)
        areas.append(new)
        selection = [new.id]
        mode = .edit
    }

    private func record() {
        history.append(areas)
    }

    private func selectNext(after rect: CGRect) {
        let next = areas.filter(\.needsCheck).min {
            $0.rect.center.distance(to: rect.center) < $1.rect.center.distance(to: rect.center)
        }
        selection = next.map { [$0.id] } ?? []
        focusToken += 1
    }

    private func nearest(to point: CGPoint) -> [MapArea] {
        Array(areas.sorted { $0.rect.distance(to: point) < $1.rect.distance(to: point) }.prefix(7))
    }

    private func typicalSize(near point: CGPoint) -> CGSize {
        let near = nearest(to: point).map(\.rect).sorted { $0.area < $1.area }
        let side = Double(image.width) / 20
        return near.isEmpty ? CGSize(width: side, height: side) : near[near.count / 2].size
    }
}
