import SwiftUI

struct CircleLocationPin: Shape {
    let frame: CircleLocationFrame

    func path(in rect: CGRect) -> Path {
        let body = frame.callout
        let center = frame.pinCenter
        let tip = frame.tip
        var path = Path()
        func bend(_ startX: CGFloat, _ startY: CGFloat, toward endX: CGFloat, _ endY: CGFloat, radius: CGFloat) {
            path.addArc(
                tangent1End: CGPoint(x: startX, y: startY), tangent2End: CGPoint(x: endX, y: endY), radius: radius
            )
        }

        path.move(to: CGPoint(x: body.midX, y: body.minY))
        bend(body.maxX, body.minY, toward: body.maxX, body.maxY, radius: 24)
        bend(body.maxX, body.maxY, toward: tip.x, body.maxY, radius: 24)
        path.addLine(to: CGPoint(x: tip.x + 30, y: body.maxY))
        path.addCurve(
            to: CGPoint(x: center.x + 20, y: center.y),
            control1: CGPoint(x: tip.x, y: body.maxY),
            control2: CGPoint(x: center.x + 20, y: center.y - 20)
        )
        path.addCurve(
            to: tip,
            control1: CGPoint(x: center.x + 20, y: center.y + 12),
            control2: CGPoint(x: tip.x + 6, y: tip.y - 7)
        )
        path.addCurve(
            to: CGPoint(x: center.x - 20, y: center.y),
            control1: CGPoint(x: tip.x - 6, y: tip.y - 7),
            control2: CGPoint(x: center.x - 20, y: center.y + 12)
        )
        path.addCurve(
            to: CGPoint(x: tip.x - 30, y: body.maxY),
            control1: CGPoint(x: center.x - 20, y: center.y - 20),
            control2: CGPoint(x: tip.x, y: body.maxY)
        )
        bend(body.minX, body.maxY, toward: body.minX, body.minY, radius: 24)
        bend(body.minX, body.minY, toward: body.maxX, body.minY, radius: 24)
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX - body.minX, dy: rect.minY - body.minY)
    }
}
