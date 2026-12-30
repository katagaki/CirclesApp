import SwiftUI

struct CircleLocationEntrance: View {
    let map: CircleLocationMap
    let placement: CircleLocationFrame.Entrance

    var body: some View {
        switch placement {
        case .marker:
            VStack(spacing: 2) {
                Circle()
                    .fill(CircleLocationArtwork.blue)
                    .strokeBorder(.white, lineWidth: 1.5)
                    .frame(width: 14, height: 14)
                Text("Location.Entrance")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(CircleLocationArtwork.ink)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        case .overview(_, let transform):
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
            .background(.white.opacity(0.95), in: .rect(cornerRadius: 16))
            .compositingGroup()
            .shadow(color: CircleLocationArtwork.ink.opacity(0.15), radius: 6, y: 2)
        }
    }

    private func drawEntrance(at point: CGPoint, in size: CGSize, context: GraphicsContext) {
        let label = context.resolve(Text("Location.Entrance")
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(CircleLocationArtwork.blue))
        let inset = label.measure(in: size).width / 2 + 8
        let center = CGPoint(x: min(max(point.x, inset), size.width - inset), y: size.height - 15)
        var leader = Path()
        leader.move(to: point)
        leader.addLine(to: CGPoint(x: center.x, y: center.y - 9))
        context.stroke(leader, with: .color(.white), lineWidth: 3)
        context.stroke(leader, with: .color(CircleLocationArtwork.blue), lineWidth: 1.5)
        context.draw(label, at: center)
        mark(point, color: CircleLocationArtwork.blue, radius: 3.5, context: context)
    }

    private func mark(_ point: CGPoint, color: Color, radius: CGFloat, context: GraphicsContext) {
        let rect = CGRect(x: point.x - radius, y: point.y - radius, width: 2 * radius, height: 2 * radius)
        let marker = Path(ellipseIn: rect)
        context.stroke(marker, with: .color(.white), lineWidth: 3)
        context.fill(marker, with: .color(color))
    }
}
