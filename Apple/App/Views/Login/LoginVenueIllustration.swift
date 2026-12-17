import SwiftUI

struct LoginVenueIllustration: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 128, size.height / 72)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -64, y: -36)

            let bridge = CGRect(x: 40, y: 15, width: 48, height: 34)
            IconDrawing.fillOutlined(in: &context, Path(roundedRect: bridge, cornerRadius: 5, style: .continuous),
                                     in: bridge, top: IconDrawing.deepBlue, bottom: IconDrawing.cyan, lineWidth: 3)
            IconDrawing.drawLine(in: &context, through: [CGPoint(x: 48, y: 38), CGPoint(x: 80, y: 38)],
                                 color: .white, width: 3)

            for x in [31, 81] {
                let glass = CGRect(x: x, y: 40, width: 16, height: 25)
                IconDrawing.fillOutlined(in: &context, Path(roundedRect: glass, cornerRadius: 3, style: .continuous),
                                         in: glass, top: IconDrawing.cyan, bottom: IconDrawing.deepBlue, lineWidth: 3)
                IconDrawing.drawLine(in: &context, through: [CGPoint(x: x + 5, y: 50), CGPoint(x: x + 5, y: 58)],
                                     color: .white, width: 2.5)
            }

            let peak = IconDrawing.polyline([CGPoint(x: 54, y: 10), CGPoint(x: 64, y: 4), CGPoint(x: 74, y: 10)])
            IconDrawing.fillOutlined(in: &context, peak, in: peak.boundingRect,
                                     top: IconDrawing.gray, bottom: IconDrawing.deepGray, lineWidth: 3)
            let roof = roofPath()
            context.fill(roof, with: .linearGradient(
                Gradient(colors: [Color(white: 0.9), IconDrawing.gray]),
                startPoint: CGPoint(x: 64, y: 10), endPoint: CGPoint(x: 64, y: 44)
            ))
            var panels = context
            panels.clip(to: roof)
            var seams = Path()
            seams.move(to: CGPoint(x: 0, y: 27))
            seams.addLine(to: CGPoint(x: 128, y: 27))
            for x in stride(from: 4, through: 124, by: 20) {
                seams.move(to: CGPoint(x: x - 20, y: 44))
                seams.addLine(to: CGPoint(x: x, y: 10))
                seams.addLine(to: CGPoint(x: x + 20, y: 44))
            }
            panels.stroke(seams, with: .color(.black.opacity(0.14)), lineWidth: 1)
            context.stroke(roof, with: .color(IconDrawing.outline), lineWidth: 3)
            IconDrawing.drawLine(in: &context, through: [CGPoint(x: 17, y: 65), CGPoint(x: 111, y: 65)],
                                 color: IconDrawing.outline, width: 3)
        }
        .accessibilityHidden(true)
    }

    private func roofPath() -> Path {
        let corners: [(point: CGPoint, radius: CGFloat)] = [
            (CGPoint(x: 3, y: 10), 3.5),
            (CGPoint(x: 31, y: 44), 3),
            (CGPoint(x: 47, y: 44), 3),
            (CGPoint(x: 64, y: 16), 2),
            (CGPoint(x: 81, y: 44), 3),
            (CGPoint(x: 97, y: 44), 3),
            (CGPoint(x: 125, y: 10), 3.5)
        ]
        var path = Path()
        path.move(to: CGPoint(x: 64, y: 10))
        for (index, corner) in corners.enumerated() {
            path.addArc(tangent1End: corner.point, tangent2End: corners[(index + 1) % corners.count].point,
                        radius: corner.radius)
        }
        path.closeSubpath()
        return path
    }
}
