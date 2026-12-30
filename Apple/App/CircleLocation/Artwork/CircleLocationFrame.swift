import CoreGraphics

struct CircleLocationFrame {
    static let ringStrokeWidth: CGFloat = 9

    let transform: CGAffineTransform
    let target: CGRect
    let highlight: CGRect
    let ring: CGRect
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
        let radius = (hypot(target.width, target.height) + Self.ringStrokeWidth) / 2 - 1
        ring = CGRect(x: target.midX - radius, y: target.midY - radius, width: radius * 2, height: radius * 2)
        tip = CGPoint(x: tipX, y: top - 1)
        callout = CGRect(x: 400 + (tipX - 400) / 2 - 232, y: top - 83 - height, width: 464, height: height)
    }

    func labelArea(in cell: CGRect) -> CGRect {
        let area = cell.insetBy(dx: 3, dy: 2)
        guard cell != target else { return area }
        let clearance = Self.ringStrokeWidth / 2 + 2.5
        let overlap = area.intersection(ring.insetBy(dx: -clearance, dy: -clearance))
        guard !overlap.isEmpty else { return area }
        if (overlap.minY...overlap.maxY).contains(target.midY) {
            let edge: CGRectEdge = cell.midX < target.midX ? .maxXEdge : .minXEdge
            return area.divided(atDistance: overlap.width, from: edge).remainder
        }
        if (overlap.minX...overlap.maxX).contains(target.midX) {
            let edge: CGRectEdge = cell.midY < target.midY ? .maxYEdge : .minYEdge
            return area.divided(atDistance: overlap.height, from: edge).remainder
        }
        return area
    }

    func isCovered(_ rect: CGRect) -> Bool {
        callout.insetBy(dx: -4, dy: -4).intersects(rect)
            || CGRect(x: tip.x - 25, y: tip.y - 62, width: 50, height: 62).intersects(rect)
    }
}
