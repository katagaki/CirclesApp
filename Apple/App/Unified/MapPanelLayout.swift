import CoreGraphics

enum MapPanelPlacement: CaseIterable {
    case automatic, left, right, bottom, floating
}

struct MapPanelState: Equatable {
    var placement: MapPanelPlacement = .automatic
    var anchor = CGPoint(x: 0.82, y: 0.34)
    var size = CGSize(width: 376, height: 664)
    var isMinimized = false
    var barPosition: CGFloat = 0.5
}

struct MapPanelLayout: Equatable {
    static let cornerRadius: CGFloat = 30
    static let minimizeDiameter: CGFloat = 36
    static let targetSize: CGFloat = 44
    static let targetInset = cornerRadius - targetSize / 2
    static let barHeight: CGFloat = 56
    static let margin: CGFloat = 20
    static let bottomClearance = barHeight + 2 * margin
    static let sideWidth: CGFloat = 360
    static let sideClearance = sideWidth + 2 * margin

    let viewport: CGSize
    let bounds: CGRect

    init(_ size: CGSize, controlCenter: CGFloat = 22) {
        viewport = size
        let top = (22...46).contains(controlCenter) ? controlCenter + 34 : 56
        bounds = CGRect(
            x: Self.margin,
            y: top,
            width: max(1, size.width - 2 * Self.margin),
            height: max(1, size.height - top - Self.margin)
        )
    }

    var allowsSideDocking: Bool { viewport.width >= 820 }

    var bottomHeight: CGFloat {
        min(436, max(260, viewport.height * 0.48), bounds.height)
    }

    func placement(for requested: MapPanelPlacement) -> MapPanelPlacement {
        switch requested {
        case .automatic:
            allowsSideDocking && viewport.width > viewport.height ? .left : .bottom
        case .left, .right:
            allowsSideDocking ? requested : .bottom
        default:
            requested
        }
    }

    func floatingSize(_ proposed: CGSize) -> CGSize {
        CGSize(
            width: min(bounds.width, 590, max(Self.sideWidth, proposed.width)),
            height: min(bounds.height, max(436, proposed.height))
        )
    }

    private func clamped(_ origin: CGPoint, size: CGSize) -> CGRect {
        CGRect(
            x: max(bounds.minX, min(origin.x, bounds.maxX - size.width)),
            y: max(bounds.minY, min(origin.y, bounds.maxY - size.height)),
            width: size.width,
            height: size.height
        )
    }

    private func anchored(size: CGSize, at anchor: CGPoint) -> CGRect {
        let position = CGPoint(
            x: bounds.minX + anchor.x * (bounds.width - size.width),
            y: bounds.minY + anchor.y * (bounds.height - size.height)
        )
        return clamped(position, size: size)
    }

    func anchor(for frame: CGRect) -> CGPoint {
        CGPoint(
            x: max(0, min(1, (frame.minX - bounds.minX) / max(1, bounds.width - frame.width))),
            y: max(0, min(1, (frame.minY - bounds.minY) / max(1, bounds.height - frame.height)))
        )
    }

    func expandedFrame(_ state: MapPanelState) -> CGRect {
        let dock = placement(for: state.placement)
        switch dock {
        case .left, .right:
            let size = CGSize(width: Self.sideWidth, height: bounds.height)
            return anchored(size: size, at: CGPoint(x: dock == .right ? 1 : 0, y: 0))
        case .bottom:
            return anchored(size: CGSize(width: bounds.width, height: bottomHeight), at: CGPoint(x: 0, y: 1))
        case .floating, .automatic:
            return anchored(size: floatingSize(state.size), at: state.anchor)
        }
    }

    func barFrame(width: CGFloat, position: CGFloat) -> CGRect {
        let size = CGSize(width: min(bounds.width, width), height: min(Self.barHeight, bounds.height))
        return anchored(size: size, at: CGPoint(x: position, y: 1))
    }

    func move(_ start: CGRect, state: MapPanelState, translation: CGSize, grab: CGPoint)
        -> (frame: CGRect, dock: MapPanelPlacement?) {
        if state.isMinimized {
            let origin = CGPoint(x: start.minX + translation.width, y: bounds.maxY - start.height)
            return (clamped(origin, size: start.size), nil)
        }
        let size = floatingSize(state.size)
        let contact = min(max(grab.x - start.minX, 0), start.width) / max(1, start.width)
        let left = start.minX + translation.width + (start.width - size.width) * contact
        let top = start.minY + translation.height
        let frame = clamped(CGPoint(x: left, y: top), size: size)
        if allowsSideDocking {
            if left < bounds.minX - 12 && translation.width < -12 { return (frame, .left) }
            if left + size.width > bounds.maxX + 12 && translation.width > 12 { return (frame, .right) }
        }
        if top + size.height > bounds.maxY + 44 && translation.height > 24 { return (frame, .bottom) }
        return (frame, nil)
    }

    func resize(_ start: CGRect, translation: CGSize) -> CGRect {
        let proposed = CGSize(width: start.width + translation.width, height: start.height + translation.height)
        let size = floatingSize(proposed)
        return CGRect(
            origin: start.origin,
            size: CGSize(
                width: min(size.width, bounds.maxX - start.minX),
                height: min(size.height, bounds.maxY - start.minY)
            )
        )
    }
}
