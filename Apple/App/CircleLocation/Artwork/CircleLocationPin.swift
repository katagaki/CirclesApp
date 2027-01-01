import SwiftUI

struct CircleLocationPin: Shape {
    static let cornerRadius: CGFloat = 24

    let frame: CircleLocationFrame

    func path(in rect: CGRect) -> Path {
        let body = frame.callout
        let pointer = frame.pointer
        let tip = frame.tip
        var path = Path()
        func bend(_ startX: CGFloat, _ startY: CGFloat, toward endX: CGFloat, _ endY: CGFloat, radius: CGFloat) {
            path.addArc(
                tangent1End: CGPoint(x: startX, y: startY), tangent2End: CGPoint(x: endX, y: endY), radius: radius
            )
        }

        path.move(to: CGPoint(x: body.midX, y: body.minY))
        bend(body.maxX, body.minY, toward: body.maxX, body.maxY, radius: Self.cornerRadius)
        bend(body.maxX, body.maxY, toward: tip.x, body.maxY, radius: Self.cornerRadius)
        bend(pointer.maxX, body.maxY, toward: tip.x, tip.y, radius: 8)
        path.addLine(to: tip)
        bend(pointer.minX, body.maxY, toward: body.minX, body.maxY, radius: 8)
        bend(body.minX, body.maxY, toward: body.minX, body.minY, radius: Self.cornerRadius)
        bend(body.minX, body.minY, toward: body.maxX, body.minY, radius: Self.cornerRadius)
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX - body.minX, dy: rect.minY - body.minY)
    }
}
