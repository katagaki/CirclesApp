import CoreGraphics

struct CircleLocationFrame {
    static let padding: CGFloat = 20
    static let overviewInset: CGFloat = 8

    enum Entrance {
        case marker(CGPoint)
        case overview(CGSize, CGAffineTransform)

        var markerRect: CGRect? {
            guard case .marker(let point) = self else { return nil }
            return CGRect(x: point.x - 46, y: point.y - 7, width: 92, height: 36)
        }
    }

    let transform: CGAffineTransform
    let target: CGRect
    let highlight: CGRect
    let ring: CGRect
    let ringBounds: CGRect
    let tip: CGPoint
    let detailsSize: CGSize
    let cutWidth: CGFloat?
    private(set) var entrance: Entrance?

    init(map: CircleLocationMap, showsHandle: Bool, detailsSize: CGSize, cutSize: CGSize? = nil) {
        self.detailsSize = detailsSize
        if let cutSize, cutSize.width > 0, cutSize.height > 0 {
            cutWidth = min(100, detailsSize.height * cutSize.width / cutSize.height)
        } else {
            cutWidth = nil
        }
        let space = map.target.rect
        let bounds = map.spaces.reduce(CGRect.null) { $0.union($1.rect) }
        let side = max(space.width, space.height)
        let minTop: CGFloat = showsHandle ? 320 : 292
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
        let radius = hypot(target.width, target.height) / 2 + 3.25
        ring = CGRect(x: target.midX - radius, y: target.midY - radius, width: radius * 2, height: radius * 2)
        ringBounds = ring.insetBy(dx: -5, dy: -5)
        tip = CGPoint(x: highlight.midX, y: ringBounds.minY - 4)
        if let door = map.entrance {
            placeEntrance(door, bounds: bounds, spaces: map.spaces)
        }
    }

    private mutating func placeEntrance(_ door: CGPoint, bounds: CGRect, spaces: [CircleLocationMap.Space]) {
        let marker = Entrance.marker(door.applying(transform))
        let visible = CGRect(x: 20, y: 156, width: 760, height: 404)
        if let label = marker.markerRect?.insetBy(dx: -4, dy: -4),
           visible.contains(label), !isCovered(label), !ringBounds.intersects(label),
           !spaces.contains(where: { label.intersects($0.rect.applying(transform)) }) {
            entrance = marker
            return
        }
        let hall = bounds.union(CGRect(origin: door, size: .zero))
        let labelHeight: CGFloat = 20
        let scale = min(148 / hall.width, (detailsSize.height - labelHeight) / hall.height)
        let size = CGSize(
            width: max(60, hall.width * scale) + 2 * Self.overviewInset,
            height: hall.height * scale + labelHeight + 2 * Self.overviewInset
        )
        entrance = .overview(size, CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: size.width - Self.overviewInset - scale * hall.maxX,
            ty: Self.overviewInset - scale * hall.minY
        ))
    }

    var callout: CGRect {
        var width = detailsSize.width + 2 * Self.padding
        if let cutWidth {
            width += cutWidth + Self.padding
        }
        if case .overview(let size, _) = entrance {
            width += size.width - 2 * Self.overviewInset + Self.padding
        }
        let height = detailsSize.height + 2 * Self.padding
        let left = min(max(24, tip.x - width / 2), 776 - width)
        return CGRect(x: left, y: tip.y - 42 - height, width: width, height: height)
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
        let overlap = area.intersection(ringBounds)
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
            || entrance?.markerRect?.insetBy(dx: -3, dy: -3).intersects(rect) == true
            || pointerBounds(at: rect.minY).intersects(rect)
    }
}
