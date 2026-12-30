import SwiftUI

struct CircleLocationPin: View {
    let frame: CircleLocationFrame

    var body: some View {
        Canvas { context, _ in
            let ring = Path(ellipseIn: frame.ring)
            context.stroke(ring, with: .color(.white), lineWidth: CircleLocationFrame.ringStrokeWidth)
            context.stroke(ring, with: .color(CircleLocationArtwork.red), lineWidth: 3.5)
            context.translateBy(x: frame.tip.x, y: frame.tip.y)
            context.scaleBy(x: 0.8, y: 0.8)
            var pin = Path()
            pin.move(to: .zero)
            pin.addCurve(to: CGPoint(x: -23, y: -35),
                         control1: CGPoint(x: -4, y: -5), control2: CGPoint(x: -23, y: -21))
            pin.addArc(center: CGPoint(x: 0, y: -35), radius: 23, startAngle: .degrees(180),
                       endAngle: .degrees(360), clockwise: false)
            pin.addCurve(to: .zero, control1: CGPoint(x: 23, y: -21), control2: CGPoint(x: 4, y: -5))
            pin.closeSubpath()
            context.stroke(pin, with: .color(.white), style: StrokeStyle(lineWidth: 7, lineJoin: .round))
            context.fill(pin, with: .color(CircleLocationArtwork.red))
            context.fill(Path(ellipseIn: CGRect(x: -9, y: -44, width: 18, height: 18)), with: .color(.white))
        }
        .shadow(color: CircleLocationArtwork.ink.opacity(0.22), radius: 3, y: 2)
    }
}
