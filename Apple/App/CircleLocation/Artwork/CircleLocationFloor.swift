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
            let selectedBlock = map.target.layout.blockID
            let others = blocks.keys.filter { $0 != selectedBlock }.sorted()
            for id in [selectedBlock] + others {
                guard let cells = blocks[id], let first = cells.first else { continue }
                let active = id == selectedBlock
                let block = first.space.block
                let hasRow = (1...2).contains(block.count) && first.space.layout.spaceNumber != 0
                let label = hasRow ? rowLabel(for: cells, avoiding: occupied) : nil
                drawGrid(cells, inTargetBlock: active, context: context)
                for cell in cells {
                    let needsBlock = cell.space.layout.spaceNumber == 0
                        || (!active && label == nil && (!hasRow || cells.count == 1))
                    drawNumber(cell, inTargetBlock: active, includesBlock: needsBlock, context: context)
                }
                if let label {
                    let tint = active ? CircleLocationArtwork.blue : CircleLocationArtwork.ink.opacity(0.78)
                    let text = Text(verbatim: block)
                        .font(.system(size: block.count == 1 ? 17 : 13, weight: .bold, design: .rounded))
                        .foregroundStyle(tint)
                    context.draw(text, at: CGPoint(x: label.midX, y: label.midY))
                    occupied.append(label)
                }
            }
        }
        .mask {
            LinearGradient(stops: [
                .init(color: .clear, location: 0.13), .init(color: .black, location: 0.37),
                .init(color: .black, location: 0.87), .init(color: .clear, location: 0.94)
            ], startPoint: .top, endPoint: .bottom)
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0), .init(color: .black, location: 0.11),
                    .init(color: .black, location: 0.89), .init(color: .clear, location: 1)
                ], startPoint: .leading, endPoint: .trailing)
            }
        }
    }

    private struct Cell {
        let space: CircleLocationMap.Space
        let rect: CGRect
    }

    private func rowLabel(for cells: [Cell], avoiding occupied: [CGRect]) -> CGRect? {
        guard let first = cells.first else { return nil }
        let bounds = cells.reduce(CGRect.null) { $0.union($1.rect) }
        let visible = CGRect(x: 30, y: 166, width: 740, height: 379)
        let width: CGFloat = first.space.block.count == 1 ? 18 : 30
        let horizontal = bounds.width > bounds.height
        let ends = horizontal ? [
            CGPoint(x: bounds.minX - width / 2 - 4, y: bounds.midY),
            CGPoint(x: bounds.maxX + width / 2 + 4, y: bounds.midY)
        ] : [
            CGPoint(x: bounds.midX, y: bounds.minY - 14),
            CGPoint(x: bounds.midX, y: bounds.maxY + 14)
        ]
        let start = min(max(98, bounds.minX + 16), bounds.maxX - 16)
        let row = cells.lazy.map(\.rect.midY).filter { $0 >= frame.callout.maxY + 14 }.min() ?? bounds.midY
        let sides = horizontal ? [
            CGPoint(x: start, y: bounds.maxY + 14), CGPoint(x: start, y: bounds.minY - 14)
        ] : [
            CGPoint(x: bounds.minX - width / 2 - 2, y: row), CGPoint(x: bounds.maxX + width / 2 + 2, y: row)
        ]
        let ring = frame.ring.insetBy(dx: -5, dy: -5)
        for point in ends + sides {
            var rect = CGRect(x: point.x - width / 2, y: point.y - 10, width: width, height: 20)
            if rect.intersects(ring) {
                if point.y > bounds.maxY { rect.origin.y = ring.maxY }
                if point.x < bounds.minX { rect.origin.x = ring.minX - width }
                if point.x > bounds.maxX { rect.origin.x = ring.maxX }
            }
            if visible.contains(rect), !frame.isCovered(rect), !ring.intersects(rect),
               !occupied.contains(where: { $0.intersects(rect) }) { return rect }
        }
        return nil
    }

    private func drawGrid(_ cells: [Cell], inTargetBlock: Bool, context: GraphicsContext) {
        var grid = Path()
        for cell in cells { grid.addRect(cell.rect) }
        context.fill(grid, with: .color(.white))
        if inTargetBlock {
            context.fill(grid, with: .color(CircleLocationArtwork.blue.opacity(0.12)))
            context.fill(Path(frame.target), with: .color(.white))
            context.fill(Path(frame.highlight), with: .color(Color(red: 1, green: 0.82, blue: 0.23)))
        }
        let line = inTargetBlock ? CircleLocationArtwork.blue.opacity(0.42) : CircleLocationArtwork.ink.opacity(0.2)
        context.stroke(grid, with: .color(line), lineWidth: 0.9)
    }

    private func drawNumber(_ cell: Cell, inTargetBlock: Bool, includesBlock: Bool, context: GraphicsContext) {
        var context = context
        let rect = cell.rect
        let selected = cell.space.layout == map.target.layout
        let tint = inTargetBlock ? CircleLocationArtwork.blue : CircleLocationArtwork.ink
        let code = MapArea.code(block: includesBlock ? cell.space.block : "", number: cell.space.layout.spaceNumber)
        let text = Text(verbatim: code)
            .font(.system(size: selected ? 17 : 14, weight: selected ? .heavy : .semibold, design: .rounded))
            .foregroundStyle(selected ? CircleLocationArtwork.ink : tint.opacity(inTargetBlock ? 0.92 : 0.57))
        let label = context.resolve(text)
        let size = label.measure(in: CGSize(width: 4000, height: 100))
        let area = frame.labelArea(in: rect)
        let scale = min(1, area.width / max(size.width, 1), area.height / max(size.height, 1))
        guard scale > 0.45 else { return }
        let width = size.width * scale
        let height = size.height * scale
        let labelBounds = CGRect(
            x: min(max(rect.midX - width / 2, area.minX), area.maxX - width),
            y: min(max(rect.midY - height / 2, area.minY), area.maxY - height),
            width: width, height: height
        )
        guard selected || !frame.isCovered(labelBounds) else { return }
        context.translateBy(x: labelBounds.midX, y: labelBounds.midY)
        context.scaleBy(x: scale, y: scale)
        context.draw(label, at: .zero)
    }
}
