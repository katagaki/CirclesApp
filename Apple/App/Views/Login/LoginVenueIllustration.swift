import SwiftUI

struct LoginVenueIllustration: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 128, size.height / 72)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -64, y: -36)

            let glass = CGRect(x: 32, y: 25, width: 64, height: 37)
            IconDrawing.fillOutlined(in: &context, Path(glass), in: glass,
                                     top: IconDrawing.blue, bottom: IconDrawing.cyan, lineWidth: 3)
            for x in [52, 64, 76] {
                IconDrawing.drawLine(in: &context, through: [CGPoint(x: x, y: 26), CGPoint(x: x, y: 61)],
                                     color: .white.opacity(0.8), width: 2)
            }
            for y in [36, 47] {
                IconDrawing.drawLine(in: &context, through: [CGPoint(x: 36, y: y), CGPoint(x: 92, y: y)],
                                     color: .white.opacity(0.8), width: 2)
            }

            for x in [34, 94] {
                var tower = context
                tower.translateBy(x: CGFloat(x), y: 0)
                drawTower(in: &tower)
            }

            let entrance = CGRect(x: 52, y: 53, width: 24, height: 10)
            IconDrawing.fillOutlined(in: &context, Path(roundedRect: entrance, cornerRadius: 2), in: entrance,
                                     top: IconDrawing.blue, bottom: IconDrawing.deepBlue, lineWidth: 3)
            IconDrawing.drawLine(in: &context, through: [CGPoint(x: 14, y: 63), CGPoint(x: 114, y: 63)],
                                 color: IconDrawing.outline, width: 3)
        }
        .accessibilityHidden(true)
    }

    private func drawTower(in context: inout GraphicsContext) {
        let pillar = CGRect(x: -8, y: 37, width: 16, height: 26)
        IconDrawing.fillOutlined(in: &context, Path(pillar), in: pillar,
                                 top: IconDrawing.deepGray, bottom: IconDrawing.gray, lineWidth: 3)
        var pyramid = Path()
        pyramid.move(to: CGPoint(x: -24, y: 7))
        pyramid.addLine(to: CGPoint(x: 24, y: 7))
        pyramid.addQuadCurve(to: CGPoint(x: 27, y: 13), control: CGPoint(x: 30, y: 7))
        pyramid.addLine(to: CGPoint(x: 8, y: 41))
        pyramid.addLine(to: CGPoint(x: -8, y: 41))
        pyramid.addLine(to: CGPoint(x: -27, y: 13))
        pyramid.addQuadCurve(to: CGPoint(x: -24, y: 7), control: CGPoint(x: -30, y: 7))
        pyramid.closeSubpath()
        IconDrawing.fillOutlined(in: &context, pyramid, in: pyramid.boundingRect,
                                 top: IconDrawing.cyan, bottom: IconDrawing.deepBlue, lineWidth: 3)
        IconDrawing.drawLine(in: &context, through: [CGPoint(x: -18, y: 14), CGPoint(x: 18, y: 14)],
                             color: .white, width: 3)
    }
}
