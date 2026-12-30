import CoreGraphics

struct CircleLocationFrame {
    static let ringStrokeWidth: CGFloat = 5.5

    enum Entrance {
        case marker(CGPoint)
        case overview(CGRect, CGAffineTransform)

        var rect: CGRect {
            switch self {
            case .marker(let point): CGRect(x: point.x - 46, y: point.y - 7, width: 92, height: 36)
            case .overview(let rect, _): rect
            }
        }
    }

    let transform: CGAffineTransform
    let target: CGRect
    let highlight: CGRect
    let ring: CGRect
    let tip: CGPoint
    let callout: CGRect
    private(set) var entrance: Entrance?

    init(map: CircleLocationMap, showsHandle: Bool) {
        let space = map.target.rect
        let bounds = map.spaces.reduce(CGRect.null) { $0.union($1.rect) }
        let side = max(space.width, space.height)
        let height: CGFloat = showsHandle ? 154 : 126
        let pointerHeight: CGFloat = 42
        let minTop = 166 + height
        let fit = min(640 / bounds.width, 375 / bounds.height)
        var scale = min(44 / side, max(32 / side, fit))
        if let door = map.entrance {
            let vertical = (520 - minTop) / max(1, door.y - space.minY)
            let horizontal = 328 / max(1, abs(door.x - map.highlight.midX))
            let fitDoor = min(vertical, horizontal)
            if fitDoor * side >= 28 { scale = min(scale, fitDoor) }
        }
        let left = (map.highlight.midX - bounds.minX) * scale
        let right = (bounds.maxX - map.highlight.midX) * scale
        var tipX = 400 + (min(left, 400) - min(right, 400)) / 2
        let bottom = (bounds.maxY - space.maxY) * scale
        var top = minTop + max(0, 181 - bottom) * 0.55
        if let door = map.entrance {
            let offsetX = (door.x - map.highlight.midX) * scale
            let offsetY = (door.y - space.minY) * scale
            if abs(offsetX) <= 328, minTop + offsetY <= 520 {
                tipX = min(max(tipX, 72 - offsetX), 728 - offsetX)
                top = min(top, 520 - offsetY)
            }
        }
        transform = CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: tipX - map.highlight.midX * scale, ty: top - space.minY * scale
        )
        target = space.applying(transform)
        highlight = map.highlight.applying(transform)
        let radius = (hypot(target.width, target.height) + Self.ringStrokeWidth) / 2 + 0.5
        ring = CGRect(x: target.midX - radius, y: target.midY - radius, width: radius * 2, height: radius * 2)
        tip = CGPoint(x: highlight.midX, y: target.minY - 2)
        callout = CGRect(x: 400 + (tipX - 400) / 2 - 232, y: tip.y - pointerHeight - height, width: 464, height: height)
        if let door = map.entrance {
            entrance = placement(for: door, bounds: bounds, spaces: map.spaces)
        }
    }

    private func placement(for door: CGPoint, bounds: CGRect, spaces: [CircleLocationMap.Space]) -> Entrance {
        let marker = Entrance.marker(door.applying(transform))
        let label = marker.rect.insetBy(dx: -4, dy: -4)
        let visible = CGRect(x: 20, y: 156, width: 760, height: 404)
        if visible.contains(label), !isCovered(label), !ring.intersects(label),
           !spaces.contains(where: { label.intersects($0.rect.applying(transform)) }) {
            return marker
        }
        let hall = bounds.union(CGRect(origin: door, size: .zero))
        let center = callout.midX > 400 ? callout.minX / 2 : (callout.maxX + 800) / 2
        let width = min(164, 2 * min(center, 800 - center) - 36)
        let scale = min((width - 28) / hall.width, (callout.height - 46) / hall.height)
        let height = max(84, hall.height * scale + 46)
        let overview = CGRect(x: center - width / 2, y: callout.midY - height / 2, width: width, height: height)
        return .overview(overview, CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: width / 2 - scale * hall.midX, ty: height / 2 - 10 - scale * hall.midY
        ))
    }

    var bubble: CGRect {
        callout.union(CGRect(origin: tip, size: .zero))
    }

    var pointer: CGRect {
        CGRect(x: tip.x - 22, y: callout.maxY, width: 44, height: tip.y - callout.maxY)
    }

    private func pointerBounds(at top: CGFloat) -> CGRect {
        let progress = min(max((top - pointer.minY) / pointer.height, 0), 1)
        return pointer.insetBy(dx: pointer.width * progress / 2 - 3, dy: 0)
    }

    func labelArea(in cell: CGRect) -> CGRect {
        var area = cell.insetBy(dx: 1.5, dy: 1)
        guard cell != target else { return area }
        let pin = pointerBounds(at: area.minY)
        if area.intersects(pin), !(cell.minX...cell.maxX).contains(tip.x) {
            let edge: CGRectEdge = cell.midX < tip.x ? .maxXEdge : .minXEdge
            area = area.divided(atDistance: area.intersection(pin).width + 1, from: edge).remainder
        }
        let clearance = Self.ringStrokeWidth / 2 + 1.5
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
            || entrance?.rect.insetBy(dx: -3, dy: -3).intersects(rect) == true
            || pointerBounds(at: rect.minY).intersects(rect)
    }
}
