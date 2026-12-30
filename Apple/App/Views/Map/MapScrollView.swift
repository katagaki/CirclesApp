import SwiftUI
import UIKit

struct MapScrollView<Content: View>: UIViewRepresentable {

    @Environment(Mapper.self) var mapper
    @Environment(Unifier.self) var unifier

    @Binding var zoomScale: CGFloat
    let fittedViewport: CGSize?
    let onTap: @MainActor () -> Void
    let onLongPress: (@MainActor (CGPoint) -> Void)?
    let content: Content

    init(
        zoomScale: Binding<CGFloat>,
        fittedViewport: CGSize? = nil,
        onTap: @escaping @MainActor () -> Void = {},
        onLongPress: (@MainActor (CGPoint) -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self._zoomScale = zoomScale
        self.fittedViewport = fittedViewport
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

        let tapRecognizer = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap)
        )
        tapRecognizer.cancelsTouchesInView = false
        tapRecognizer.delegate = context.coordinator
        scrollView.addGestureRecognizer(tapRecognizer)

        if onLongPress != nil {
            let longPressRecognizer = UILongPressGestureRecognizer(
                target: context.coordinator,
                action: #selector(Coordinator.handleLongPress(_:))
            )
            scrollView.addGestureRecognizer(longPressRecognizer)
        }

        context.coordinator.hostingController = hostingController
        context.coordinator.mapper = mapper

        NSLayoutConstraint.activate([
            hostingController.view.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            hostingController.view.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor)
        ])

        return scrollView
    }

    func updateUIView(_ scrollView: UIScrollView, context: Context) {
        context.coordinator.parent = self
        if let hostingController = context.coordinator.hostingController {
            hostingController.rootView = content
            hostingController.view.setNeedsLayout()
            hostingController.view.layoutIfNeeded()
            hostingController.view.invalidateIntrinsicContentSize()
        }

        if let fittedViewport {
            let size = mapper.canvasSize
            scrollView.minimumZoomScale = min(1, fittedViewport.width / size.width, fittedViewport.height / size.height)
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

        if let position = mapper.zoomToPosition {
            zoom(scrollView, to: position)
            Task {
                mapper.zoomToPosition = nil
            }
        }

        if let position = mapper.scrollToPosition {
            let zoomScale = scrollView.zoomScale

            let scaledX = position.x * zoomScale
            let scaledY = position.y * zoomScale

            let halfWidth = scrollView.bounds.width / 2
            let halfHeight = scrollView.bounds.height / 2

            let centeredX = max(0, min(scaledX - halfWidth,
                                       scrollView.contentSize.width - scrollView.bounds.width))

            let minScrollY = -scrollView.adjustedContentInset.top
            let maxScrollY = max(
                minScrollY,
                scrollView.contentSize.height - scrollView.bounds.height + scrollView.safeAreaInsets.bottom
            )

            let centeredY = max(minScrollY, min(scaledY - halfHeight, maxScrollY))

            let centeredOffset = CGPoint(x: centeredX, y: centeredY)
            scrollView.setContentOffset(centeredOffset, animated: true)
            Task {
                mapper.scrollToPosition = nil
            }
        }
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

        @MainActor @objc func handleTap() {
            parent.onTap()
        }

        @MainActor @objc func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
            guard recognizer.state == .began, let contentView = hostingController?.view else { return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            parent.onLongPress?(recognizer.location(in: contentView))
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}
