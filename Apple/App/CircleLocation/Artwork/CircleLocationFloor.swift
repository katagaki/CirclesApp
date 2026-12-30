import SwiftUI

struct CircleLocationFloor: View {
    let map: CircleLocationMap
    let frame: CircleLocationFrame

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            context.fill(Path(bounds), with: .color(Color(red: 0.9, green: 0.95, blue: 1)))
            var blocks: [Int: [Cell]] = [:]
            for space in map.spaces {
                let rect = space.rect.applying(frame.transform)
                guard bounds.intersects(rect), rect.width > 3, rect.height > 3 else { continue }
                blocks[space.layout.blockID, default: []].append(Cell(space: space, rect: rect))
            }
            var occupied = blocks.values.flatMap { $0.map(\.rect) }
            for id in blocks.keys.sorted() {
                guard let cells = blocks[id], let first = cells.first else { continue }
                let active = id == map.target.layout.blockID
                let block = first.space.block
                let badge = block.isEmpty || block.count > 2 || first.space.layout.spaceNumber == 0
                    ? nil : badgeRect(for: cells, avoiding: occupied)
                for cell in cells {
                    draw(cell, inTargetBlock: active, includesBlock: badge == nil, context: context)
                }
                if let badge {
                    let tint = active ? CircleLocationArtwork.blue : Color(red: 0.45, green: 0.51, blue: 0.64)
                    let outline = Path(ellipseIn: badge)
                    context.stroke(outline, with: .color(.white), lineWidth: 3)
                    context.fill(outline, with: .color(tint))
                    let label = Text(verbatim: block)
                        .font(.system(size: block.count == 1 ? 18 : 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    context.draw(label, at: CGPoint(x: badge.midX, y: badge.midY))
                    occupied.append(badge)
                }
            }
        }
        .mask {
            LinearGradient(stops: [
                .init(color: .clear, location: 0.13), .init(color: .black, location: 0.37),
                .init(color: .black, location: 0.84), .init(color: .clear, location: 0.94)
            ], startPoint: .top, endPoint: .bottom)
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0), .init(color: .black, location: 0.14),
                    .init(color: .black, location: 0.86), .init(color: .clear, location: 1)
                ], startPoint: .leading, endPoint: .trailing)
            }
        }
    }

    private struct Cell {
        let space: CircleLocationMap.Space
        let rect: CGRect
    }

    private func badgeRect(for cells: [Cell], avoiding occupied: [CGRect]) -> CGRect? {
        let bounds = cells.reduce(CGRect.null) { $0.union($1.rect) }
        let visible = CGRect(x: 40, y: 158, width: 720, height: 388)
        func fits(_ badge: CGRect) -> Bool {
            visible.contains(badge) && !frame.isCovered(badge)
                && !frame.target.insetBy(dx: -16, dy: -16).intersects(badge)
        }
        let ends = bounds.width > bounds.height ? [
            CGPoint(x: bounds.minX - 18, y: bounds.midY), CGPoint(x: bounds.maxX + 18, y: bounds.midY)
        ] : [
            CGPoint(x: bounds.midX, y: bounds.minY - 18), CGPoint(x: bounds.midX, y: bounds.maxY + 18)
        ]
        for point in ends {
            let badge = CGRect(x: point.x - 15, y: point.y - 15, width: 30, height: 30)
            if fits(badge), !occupied.contains(where: { $0.intersects(badge) }) { return badge }
        }

        // A block can continue past both edges of the crop. Label it where four tables meet.
        var corners: [CGPoint: Int] = [:]
        for cell in cells where cell.rect.width >= 44 && cell.rect.height >= 44 {
            for edgeX in [cell.rect.minX, cell.rect.maxX] {
                for edgeY in [cell.rect.minY, cell.rect.maxY] {
                    corners[CGPoint(x: edgeX.rounded(), y: edgeY.rounded()), default: 0] += 1
                }
            }
        }
        let center = CGPoint(x: bounds.midX, y: frame.target.maxY + 52)
        let candidates = corners.compactMap { point, count -> CGRect? in
            let badge = CGRect(x: point.x - 15, y: point.y - 15, width: 30, height: 30)
            return count == 4 && fits(badge) ? badge : nil
        }
        return candidates.min {
            let first = hypot($0.midX - center.x, $0.midY - center.y)
            let second = hypot($1.midX - center.x, $1.midY - center.y)
            return (first, $0.midY, $0.midX) < (second, $1.midY, $1.midX)
        }
    }

    private func draw(_ cell: Cell, inTargetBlock: Bool, includesBlock: Bool, context: GraphicsContext) {
        var context = context
        let rect = cell.rect
        let selected = cell.space.layout == map.target.layout
        let outline = Path(rect.insetBy(dx: 1.5, dy: 1.5))
        let tint = inTargetBlock ? CircleLocationArtwork.blue : CircleLocationArtwork.ink
        context.fill(outline, with: .color(.white))
        if selected {
            var fill = context
            fill.clip(to: outline)
            fill.fill(Path(frame.highlight), with: .color(Color(red: 1, green: 0.82, blue: 0.23)))
        } else if inTargetBlock {
            context.fill(outline, with: .color(tint.opacity(0.12)))
        }
        context.stroke(outline, with: .color(tint.opacity(inTargetBlock ? 0.42 : 0.15)), lineWidth: 1)
        let code = MapArea.code(block: includesBlock ? cell.space.block : "", number: cell.space.layout.spaceNumber)
        let text = Text(verbatim: code)
            .font(.system(size: 18, weight: selected ? .heavy : .semibold, design: .rounded))
            .foregroundStyle(selected ? CircleLocationArtwork.ink : tint.opacity(inTargetBlock ? 0.92 : 0.57))
        let label = context.resolve(text)
        let size = label.measure(in: CGSize(width: 4000, height: 100))
        let area = frame.labelArea(in: rect)
        let scale = min(1, area.width / max(size.width, 1), area.height / max(size.height, 1))
        guard scale > 0.45, selected || !frame.isCovered(rect.insetBy(dx: rect.width * 0.22, dy: rect.height * 0.28))
        else { return }
        let halfWidth = size.width * scale / 2
        let halfHeight = size.height * scale / 2
        context.translateBy(
            x: min(max(rect.midX, area.minX + halfWidth), area.maxX - halfWidth),
            y: min(max(rect.midY, area.minY + halfHeight), area.maxY - halfHeight)
        )
        context.scaleBy(x: scale, y: scale)
        context.draw(label, at: .zero)
    }
}
