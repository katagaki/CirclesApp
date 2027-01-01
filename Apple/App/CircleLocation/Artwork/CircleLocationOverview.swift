import SwiftUI

struct CircleLocationOverview: View {
    let map: CircleLocationMap
    let transform: CGAffineTransform

    var body: some View {
        Canvas { context, size in
            guard let door = map.entrance else { return }
            var tables = Path()
            var block = Path()
            for space in map.spaces {
                let rect = space.rect.applying(transform)
                if space.layout.blockID == map.target.layout.blockID {
                    block.addRect(rect)
                } else {
                    tables.addRect(rect)
                }
            }
            context.fill(tables, with: .color(CircleLocationArtwork.ink.opacity(0.24)))
            context.fill(block, with: .color(CircleLocationArtwork.blue.opacity(0.7)))
            drawEntrance(at: door.applying(transform), in: size, context: context)
            mark(map.center.applying(transform), color: CircleLocationArtwork.red, radius: 4.5, context: context)
        }
    }

    private func drawEntrance(at point: CGPoint, in size: CGSize, context: GraphicsContext) {
        let label = context.resolve(Text("Location.Entrance")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(CircleLocationArtwork.blue))
        let labelSize = label.measure(in: size)
        let inset = CircleLocationFrame.overviewInset
        let side = labelSize.width / 2 + inset
        let bottom = CGPoint(x: min(max(point.x, side), size.width - side), y: size.height - inset)
        var leader = Path()
        leader.move(to: point)
        leader.addLine(to: CGPoint(x: bottom.x, y: bottom.y - labelSize.height))
        context.stroke(leader, with: .color(.white), lineWidth: 3)
        context.stroke(leader, with: .color(CircleLocationArtwork.blue), lineWidth: 1.5)
        context.draw(label, at: bottom, anchor: .bottom)
        mark(point, color: CircleLocationArtwork.blue, radius: 3.5, context: context)
    }

    private func mark(_ point: CGPoint, color: Color, radius: CGFloat, context: GraphicsContext) {
        let rect = CGRect(x: point.x - radius, y: point.y - radius, width: 2 * radius, height: 2 * radius)
        let marker = Path(ellipseIn: rect)
        context.stroke(marker, with: .color(.white), lineWidth: 3)
        context.fill(marker, with: .color(color))
    }
}
