import SwiftUI

struct CircleLocationPin: Shape {
    let frame: CircleLocationFrame

    func path(in rect: CGRect) -> Path {
        let body = frame.callout
        let tag = frame.tag
        let tip = frame.tip
        let corner: CGFloat = 9
        let base = min(max(tip.x, tag.minX + 2 * corner), tag.maxX - 2 * corner)
        var path = Path()
        func bend(_ startX: CGFloat, _ startY: CGFloat, toward endX: CGFloat, _ endY: CGFloat, radius: CGFloat) {
            path.addArc(
                tangent1End: CGPoint(x: startX, y: startY), tangent2End: CGPoint(x: endX, y: endY), radius: radius
            )
        }

        path.move(to: CGPoint(x: body.midX, y: body.minY))
        bend(body.maxX, body.minY, toward: body.maxX, body.maxY, radius: 24)
        bend(body.maxX, body.maxY, toward: tag.maxX, body.maxY, radius: 24)
        bend(tag.maxX, body.maxY, toward: tag.maxX, tag.maxY, radius: 17)
        bend(tag.maxX, tag.maxY, toward: tip.x, tag.maxY, radius: corner)
        path.addLine(to: CGPoint(x: base + corner, y: tag.maxY))
        path.addLine(to: tip)
        path.addLine(to: CGPoint(x: base - corner, y: tag.maxY))
        bend(tag.minX, tag.maxY, toward: tag.minX, body.maxY, radius: corner)
        bend(tag.minX, body.maxY, toward: body.minX, body.maxY, radius: 17)
        bend(body.minX, body.maxY, toward: body.minX, body.minY, radius: 24)
        bend(body.minX, body.minY, toward: body.maxX, body.minY, radius: 24)
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX - body.minX, dy: rect.minY - body.minY)
    }
}
