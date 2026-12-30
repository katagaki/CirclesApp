import SwiftUI
import UIKit

struct MapScrollView<Content: View>: UIViewRepresentable {

    @Environment(Mapper.self) var mapper
    @Environment(Unifier.self) var unifier

    @Binding var zoomScale: CGFloat
    let fittedViewport: CGSize?
    let initialViewport: MapViewport?
    let onTap: @MainActor (CGPoint) -> Void
    let onLongPress: (@MainActor (CGPoint) -> Void)?
    let content: Content

    init(
        zoomScale: Binding<CGFloat>,
        fittedViewport: CGSize? = nil,
        initialViewport: MapViewport? = nil,
        onTap: @escaping @MainActor (CGPoint) -> Void,
        onLongPress: (@MainActor (CGPoint) -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self._zoomScale = zoomScale
        self.fittedViewport = fittedViewport
        self.initialViewport = initialViewport
        self.onTap = onTap
        self.onLongPress = onLongPress
        self.content = content()
    }

    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.delegate = context.coordinator
        scrollView.contentInsetAdjustmentBehavior = fittedViewport == nil ? .always : .never
        scrollView.minimumZoomScale = 0.25
        scrollView.maximumZoomScale = 3.0

        let hostingController = UIHostingController(rootView: content)
        hostingController.view.backgroundColor = .clear
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false

        scrollView.clipsToBounds = false
        scrollView.addSubview(hostingController.view)

        context.coordinator.installTaps(on: scrollView)

        if onLongPress != nil {
            let longPressRecognizer = UILongPressGestureRecognizer(
                target: context.coordinator,
                action: #selector(Coordinator.handleLongPress(_:))
            )
            scrollView.addGestureRecognizer(longPressRecognizer)
        }

        context.coordinator.hostingController = hostingController
        context.coordinator.mapper = mapper
        mapper.scrollView = scrollView

        NSLayoutConstraint.activate([
            hostingController.view.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            hostingController.view.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor)
        ])

        return scrollView
    }

    func updateUIView(_ scrollView: UIScrollView, context: Context) {
        let viewport = viewportToRestore(in: scrollView, coordinator: context.coordinator)
        context.coordinator.parent = self
        if let hostingController = context.coordinator.hostingController {
            hostingController.rootView = content
            hostingController.view.setNeedsLayout()
            hostingController.view.layoutIfNeeded()
            hostingController.view.invalidateIntrinsicContentSize()
        }

        if let fittedViewport {
            let size = mapper.canvasSize
            let fit = min(1, fittedViewport.width / size.width, fittedViewport.height / size.height)
            scrollView.minimumZoomScale = min(fit, initialViewport.map { $0.scaledWidth / size.width } ?? fit)
        } else if scrollView.contentInset.top != unifier.topStatusInset {
            scrollView.contentInset.top = unifier.topStatusInset
        }

        if context.coordinator.persistedZoomScale != zoomScale {
            context.coordinator.persistedZoomScale = zoomScale
            scrollView.setZoomScale(zoomScale, animated: false)
            if mapper.zoomScale != scrollView.zoomScale {
                mapper.zoomScale = scrollView.zoomScale
            }
        }
        context.coordinator.centerMap(in: scrollView)
        if let viewport, let fittedViewport {
            scrollView.contentOffset = viewport.offset(
                in: fittedViewport, canvas: mapper.canvasSize, zoom: scrollView.zoomScale
            )
        }

        if let position = mapper.zoomToPosition {
            zoom(scrollView, to: position)
            Task {
                mapper.zoomToPosition = nil
            }
        }

        if let position = mapper.scrollToPosition {
            scroll(scrollView, to: position)
            Task {
                mapper.scrollToPosition = nil
            }
        }
    }

    private func viewportToRestore(in scrollView: UIScrollView, coordinator: Coordinator) -> MapViewport? {
        if coordinator.persistedZoomScale == nil { return initialViewport }
        guard let previous = coordinator.parent.fittedViewport, previous != fittedViewport else { return nil }
        return MapViewport(
            visible: CGRect(origin: scrollView.contentOffset, size: previous),
            canvas: mapper.canvasSize,
            zoom: scrollView.zoomScale
        )
    }

    private func scroll(_ scrollView: UIScrollView, to position: CGPoint) {
        let size = scrollView.bounds.size
        let scaledX = position.x * scrollView.zoomScale
        let scaledY = position.y * scrollView.zoomScale
        let minY = -scrollView.adjustedContentInset.top
        let maxY = max(minY, scrollView.contentSize.height - size.height + scrollView.safeAreaInsets.bottom)
        let offset = CGPoint(
            x: max(0, min(scaledX - size.width / 2, scrollView.contentSize.width - size.width)),
            y: max(minY, min(scaledY - size.height / 2, maxY))
        )
        scrollView.setContentOffset(offset, animated: true)
    }

    private func zoom(_ scrollView: UIScrollView, to position: CGPoint) {
        let targetScale = scrollView.zoomScale >= scrollView.maximumZoomScale - 0.01
            ? 1.0
            : min(scrollView.zoomScale * 2.0, scrollView.maximumZoomScale)
        let size = CGSize(
            width: scrollView.bounds.width / targetScale,
            height: scrollView.bounds.height / targetScale
        )
        let rect = CGRect(
            x: position.x - size.width / 2,
            y: position.y - size.height / 2,
            width: size.width,
            height: size.height
        )
        scrollView.zoom(to: rect, animated: true)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIScrollViewDelegate, UIGestureRecognizerDelegate {
        var parent: MapScrollView
        var hostingController: UIHostingController<Content>?
        var mapper: Mapper?
        var persistedZoomScale: CGFloat?

        init(_ parent: MapScrollView) {
            self.parent = parent
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            return hostingController?.view
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            centerMap(in: scrollView)
            if let mapper, mapper.zoomScale != scrollView.zoomScale {
                mapper.zoomScale = scrollView.zoomScale
            }
        }

        func centerMap(in scrollView: UIScrollView) {
            guard let viewport = parent.fittedViewport, let mapper else { return }
            let horizontal = max(0, (viewport.width - mapper.canvasSize.width * scrollView.zoomScale) / 2)
            let vertical = max(0, (viewport.height - mapper.canvasSize.height * scrollView.zoomScale) / 2)
            let insets = UIEdgeInsets(top: vertical, left: horizontal, bottom: vertical, right: horizontal)
            if scrollView.contentInset != insets {
                scrollView.contentInset = insets
            }
        }

        func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
            persistedZoomScale = scale
            parent.zoomScale = scale
        }

        @MainActor func installTaps(on scrollView: UIScrollView) {
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            tap.cancelsTouchesInView = false
            tap.delegate = self
            scrollView.addGestureRecognizer(tap)
            guard parent.fittedViewport != nil else { return }
            let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
            doubleTap.numberOfTapsRequired = 2
            scrollView.addGestureRecognizer(doubleTap)
            tap.require(toFail: doubleTap)
            tap.require(toFail: scrollView.panGestureRecognizer)
            if let pinch = scrollView.pinchGestureRecognizer {
                tap.require(toFail: pinch)
            }
        }

        @MainActor @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let content = hostingController?.view else { return }
            parent.onTap(recognizer.location(in: content))
        }

        @MainActor @objc func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
            guard let scrollView = recognizer.view as? UIScrollView,
                  let content = hostingController?.view else { return }
            parent.zoom(scrollView, to: recognizer.location(in: content))
        }

        @MainActor @objc func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
            guard recognizer.state == .began, let contentView = hostingController?.view else { return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            parent.onLongPress?(recognizer.location(in: contentView))
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard parent.fittedViewport != nil, let view = gestureRecognizer.view as? UIScrollView else { return true }
            return !view.isDecelerating && !view.isDragging && !view.isZooming && !view.isZoomBouncing
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            parent.fittedViewport == nil
        }
    }
}
