import CoreGraphics

struct MapViewport {
    let center: CGPoint
    let scaledWidth: CGFloat
    let canvasWidth: CGFloat

    init?(visible: CGRect, canvas: CGSize, zoom: CGFloat) {
        guard !visible.isEmpty, canvas.width > 0, canvas.height > 0, zoom > 0 else { return nil }
        canvasWidth = canvas.width
        scaledWidth = canvas.width * zoom
        center = CGPoint(
            x: visible.midX / scaledWidth,
            y: visible.midY / (canvas.height * zoom)
        )
    }

    func offset(in viewport: CGSize, canvas: CGSize, zoom: CGFloat) -> CGPoint {
        func origin(_ fraction: CGFloat, _ content: CGFloat, _ visible: CGFloat) -> CGFloat {
            let extent = content * zoom
            if extent <= visible { return (extent - visible) / 2 }
            return min(max(0, fraction * extent - visible / 2), extent - visible)
        }
        return CGPoint(
            x: origin(center.x, canvas.width, viewport.width),
            y: origin(center.y, canvas.height, viewport.height)
        )
    }
}
