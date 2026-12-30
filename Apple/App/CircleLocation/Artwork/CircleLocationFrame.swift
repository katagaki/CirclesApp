import CoreGraphics

struct CircleLocationFrame {
    let transform: CGAffineTransform
    let target: CGRect
    let highlight: CGRect
    let tip: CGPoint
    let callout: CGRect

    init(map: CircleLocationMap, showsHandle: Bool) {
        let space = map.target.rect
        let scale = 52 / max(space.width, space.height)
        let bounds = map.spaces.reduce(CGRect.null) { $0.union($1.rect) }
        let left = (map.highlight.midX - bounds.minX) * scale
        let right = (bounds.maxX - map.highlight.midX) * scale
        let tipX = 400 + (min(left, 400) - min(right, 400)) / 2
        let bottom = (bounds.maxY - space.maxY) * scale
        let height: CGFloat = showsHandle ? 154 : 126
        let top = 197 + height + max(0, 176 - bottom) * 0.6
        transform = CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: tipX - map.highlight.midX * scale, ty: top - space.minY * scale
        )
        target = space.applying(transform)
        highlight = map.highlight.applying(transform)
        tip = CGPoint(x: tipX, y: top - 1)
        callout = CGRect(x: 400 + (tipX - 400) / 2 - 232, y: top - 83 - height, width: 464, height: height)
    }

    func isCovered(_ rect: CGRect) -> Bool {
        callout.insetBy(dx: -4, dy: -4).intersects(rect)
            || CGRect(x: tip.x - 25, y: tip.y - 62, width: 50, height: 62).intersects(rect)
    }
}
