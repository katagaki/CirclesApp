import CoreImage.CIFilterBuiltins
import UIKit

final class MapEditorCanvasView: UIScrollView, UIScrollViewDelegate, UIGestureRecognizerDelegate {

    private enum Grip {
        case move, corner(Int)
    }

    private let model: MapEditorModel
    private let content = UIView()
    private let imageView = UIImageView()
    private var isInverted = false
    private let casingLayer = CAShapeLayer()
    private let checkedLayer = CAShapeLayer()
    private let uncheckedLayer = CAShapeLayer()
    private let selectedLayer = CAShapeLayer()
    private let gripLayer = CAShapeLayer()
    private let marqueeLayer = CAShapeLayer()
    private let editPan = UIPanGestureRecognizer()

    private var areas: [MapArea] = []
    private var selection: Set<UUID> = []
    private var mode: MapEditorModel.Mode = .edit
    private var focusToken = 0
    private var panelInset: CGFloat = 0
    private var grip: Grip?
    private var draft: CGRect?
    private var fittedSize: CGSize = .zero

    init(model: MapEditorModel) {
        self.model = model
        super.init(frame: .zero)
        let size = CGSize(width: model.image.width, height: model.image.height)
        imageView.image = UIImage(cgImage: model.image)
        imageView.frame = CGRect(origin: .zero, size: size)
        content.frame = imageView.frame
        content.addSubview(imageView)
        for layer in [casingLayer, checkedLayer, uncheckedLayer, selectedLayer, gripLayer, marqueeLayer] {
            layer.actions = ["path": NSNull(), "lineWidth": NSNull()]
            content.layer.addSublayer(layer)
        }
        addSubview(content)
        contentSize = size
        delegate = self
        backgroundColor = .systemBackground
        topEdgeEffect.style = .soft
        scrollsToTop = false
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        accessibilityIdentifier = "MapEditorCanvas"

        editPan.maximumNumberOfTouches = 1
        editPan.addTarget(self, action: #selector(handlePan))
        editPan.delegate = self
        content.addGestureRecognizer(editPan)
        panGestureRecognizer.require(toFail: editPan)
        content.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
        applyColors()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _) in view.applyColors() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func update(
        areas: [MapArea], selection: Set<UUID>, mode: MapEditorModel.Mode,
        focusToken: Int, bottomInset: CGFloat, isInverted: Bool
    ) {
        if isInverted != self.isInverted {
            self.isInverted = isInverted
            imageView.image = isInverted ? invertedImage() : UIImage(cgImage: model.image)
            applyColors()
        }
        let selectionChanged = selection != self.selection
        let insetChanged = bottomInset != panelInset
        self.areas = areas
        self.selection = selection
        self.mode = mode
        panelInset = bottomInset
        panGestureRecognizer.minimumNumberOfTouches = mode == .edit ? 1 : 2
        if insetChanged { recenter() }
        redraw()
        if focusToken != self.focusToken || ((selectionChanged || insetChanged) && selection.count == 1) {
            let side = areas.first { selection.contains($0.id) }
                .map { max($0.rect.width, $0.rect.height) * zoomScale } ?? 100
            focus(zooming: focusToken != self.focusToken || side < 48)
            self.focusToken = focusToken
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != fittedSize, bounds.width > 0 else { return }
        fittedSize = bounds.size
        let fit = min(bounds.width / contentBounds.width, visibleHeight / contentBounds.height)
        minimumZoomScale = fit * 0.9
        maximumZoomScale = max(4, fit * 6)
        zoomScale = max(fit, min(bounds.width / contentBounds.width, fit * 1.6))
        recenter()
        contentOffset = CGPoint(x: -contentInset.left, y: -contentInset.top)
        redraw()
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { content }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        recenter()
        redraw()
    }

    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard recognizer === editPan else { return super.gestureRecognizerShouldBegin(recognizer) }
        let location = editPan.location(in: content), moved = editPan.translation(in: content)
        return grip(at: CGPoint(x: location.x - moved.x, y: location.y - moved.y))
    }

    private var contentBounds: CGRect { CGRect(x: 0, y: 0, width: model.image.width, height: model.image.height) }
    private var visibleHeight: CGFloat { max(120, bounds.height - safeAreaInsets.top - panelInset) }

    private func recenter() {
        let size = CGSize(width: contentBounds.width * zoomScale, height: contentBounds.height * zoomScale)
        let x = max((bounds.width - size.width) / 2, 0), y = max((visibleHeight - size.height) / 2, 0)
        contentInset = UIEdgeInsets(top: safeAreaInsets.top + y, left: x, bottom: panelInset + y, right: x)
    }

    private func focus(zooming: Bool) {
        guard let area = areas.first(where: { selection.contains($0.id) }) else { return }
        layoutIfNeeded()
        let longest = max(area.rect.width, area.rect.height)
        var scale = zoomScale
        if zooming {
            scale = min(max(zoomScale, 72 / longest), min(bounds.width, visibleHeight) * 0.7 / longest)
            scale = min(max(scale, minimumZoomScale), maximumZoomScale)
        }
        let window = CGRect(
            x: (contentOffset.x) / zoomScale, y: (contentOffset.y + safeAreaInsets.top) / zoomScale,
            width: bounds.width / zoomScale, height: visibleHeight / zoomScale
        ).insetBy(dx: 24 / zoomScale, dy: 24 / zoomScale)
        if scale == zoomScale && window.contains(area.rect) { return }
        UIView.animate(withDuration: 0.3, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.zoomScale = scale
            let inset = self.contentInset
            let limitX = max(-inset.left, self.contentBounds.width * scale - self.bounds.width + inset.right)
            let limitY = max(-inset.top, self.contentBounds.height * scale - self.bounds.height + inset.bottom)
            let middle = self.safeAreaInsets.top + self.visibleHeight / 2
            self.contentOffset = CGPoint(
                x: min(max(area.rect.midX * scale - self.bounds.width / 2, -inset.left), limitX),
                y: min(max(area.rect.midY * scale - middle, -inset.top), limitY)
            )
        }
    }

    private func invertedImage() -> UIImage? {
        let filter = CIFilter.colorInvert()
        filter.inputImage = CIImage(cgImage: model.image)
        guard let output = filter.outputImage else { return nil }
        return CIContext().createCGImage(output, from: output.extent).map { UIImage(cgImage: $0) }
    }

    private func applyColors() {
        let accent = tintColor.resolvedColor(with: traitCollection)
        casingLayer.strokeColor = (isInverted ? UIColor.black : .white).cgColor
        casingLayer.fillColor = nil
        style(checkedLayer, .systemGreen, fill: 0.12)
        style(uncheckedLayer, .systemOrange, fill: 0.2)
        style(selectedLayer, accent, fill: 0.25)
        style(gripLayer, accent, fill: 0)
        gripLayer.fillColor = UIColor.white.cgColor
        style(marqueeLayer, accent, fill: 0.1)
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        applyColors()
    }

    private func style(_ layer: CAShapeLayer, _ color: UIColor, fill: CGFloat) {
        layer.strokeColor = color.cgColor
        layer.fillColor = color.withAlphaComponent(fill).cgColor
    }

    private func redraw() {
        let checked = CGMutablePath(), unchecked = CGMutablePath(), selected = CGMutablePath(), grips = CGMutablePath()
        for area in areas {
            if selection.contains(area.id) {
                let rect = selection.count == 1 ? draftedRect(area.rect) : area.rect
                selected.addRect(rect)
                if selection.count == 1, mode == .edit {
                    for corner in corners(rect) {
                        let radius = 6 / zoomScale
                        grips.addEllipse(in: CGRect(origin: corner, size: .zero).insetBy(dx: -radius, dy: -radius))
                    }
                }
            } else if area.needsCheck {
                unchecked.addRect(area.rect)
            } else {
                checked.addRect(area.rect)
            }
        }
        let casing = CGMutablePath()
        [checked, unchecked, selected].forEach { casing.addPath($0) }
        casingLayer.path = casing
        let sides = areas.map { min($0.rect.width, $0.rect.height) }.sorted()
        let points = min(1.5, max(0.5, (sides.isEmpty ? 100 : sides[sides.count / 2]) * zoomScale / 14))
        casingLayer.lineWidth = points * 2 / zoomScale
        checkedLayer.path = checked
        uncheckedLayer.path = unchecked
        selectedLayer.path = selected
        gripLayer.path = grips
        marqueeLayer.path = mode == .edit ? nil : draft.map { CGPath(rect: $0, transform: nil) }
        let line = points / zoomScale
        checkedLayer.lineWidth = line
        uncheckedLayer.lineWidth = line
        marqueeLayer.lineWidth = line
        gripLayer.lineWidth = line
        selectedLayer.lineWidth = line * 2
    }

    private func draftedRect(_ rect: CGRect) -> CGRect {
        mode == .edit ? draft ?? rect : rect
    }

    private func corners(_ rect: CGRect) -> [CGPoint] {
        [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
         CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
    }

    func grip(at point: CGPoint) -> Bool {
        guard mode == .edit else { return true }
        grip = nil
        guard selection.count == 1,
              let rect = areas.first(where: { selection.contains($0.id) })?.rect else { return false }
        let nearest = corners(rect).enumerated().min {
            $0.element.distance(to: point) < $1.element.distance(to: point)
        }!
        let middle = rect.insetBy(dx: rect.width / 3, dy: rect.height / 3)
        if nearest.element.distance(to: point) < 22 / zoomScale, !middle.contains(point) {
            grip = .corner(nearest.offset)
        } else if rect.contains(point) {
            grip = .move
        }
        return grip != nil
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        model.tap(recognizer.location(in: content), tolerance: 14 / zoomScale)
    }

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        let location = recognizer.location(in: content), moved = recognizer.translation(in: content)
        let start = CGPoint(x: location.x - moved.x, y: location.y - moved.y)
        switch recognizer.state {
        case .began, .changed:
            draft = draftRect(from: start, to: location, moved: moved)
            redraw()
        case .ended:
            let result = draft
            draft = nil
            if let result, result.width > 3, result.height > 3 {
                mode == .edit ? model.resize(to: result) : model.drag(result)
            }
            redraw()
        default:
            draft = nil
            redraw()
        }
    }

    private func draftRect(from start: CGPoint, to end: CGPoint, moved: CGPoint) -> CGRect? {
        guard mode == .edit else {
            return CGRect(x: start.x, y: start.y, width: moved.x, height: moved.y).standardized
        }
        guard let grip, let rect = areas.first(where: { selection.contains($0.id) })?.rect else { return nil }
        switch grip {
        case .move:
            return rect.offsetBy(dx: moved.x, dy: moved.y)
        case .corner(let index):
            let fixed = corners(rect)[(index + 2) % 4], held = corners(rect)[index]
            return CGRect(
                x: fixed.x, y: fixed.y,
                width: held.x + moved.x - fixed.x, height: held.y + moved.y - fixed.y
            ).standardized
        }
    }
}
