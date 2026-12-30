import SwiftUI

struct GuidePictureInPictureIcon: View {

    enum Kind {
        case float
        case controls
        case restore
    }

    let kind: Kind

    var body: some View {
        Canvas { context, _ in
            switch kind {
            case .float: drawHome(in: &context)
            case .controls: drawControls(in: &context)
            case .restore: drawMap(in: &context)
            }
        }
        .frame(width: 36, height: 36)
        .accessibilityHidden(true)
    }

    private func drawHome(in context: inout GraphicsContext) {
        let screen = CGRect(x: 1, y: 3, width: 29, height: 25)
        IconDrawing.fillOutlined(
            in: &context, IconDrawing.roundedRect(screen), in: screen,
            top: IconDrawing.cyan.opacity(0.2), bottom: IconDrawing.blue.opacity(0.35), lineWidth: 1.8
        )
        for (x, y) in [(5, 7), (13, 7), (21, 7), (5, 15)] {
            let tile = CGRect(x: x, y: y, width: 5, height: 5)
            context.fill(IconDrawing.roundedRect(tile), with: .color(IconDrawing.outline.opacity(0.55)))
        }
        let window = CGRect(x: 12, y: 14, width: 23, height: 19)
        IconDrawing.fillOutlined(
            in: &context, IconDrawing.roundedRect(window), in: window,
            top: IconDrawing.blue, bottom: IconDrawing.deepBlue, lineWidth: 1.8
        )
        IconDrawing.drawLine(in: &context, through: [
            CGPoint(x: 20, y: 28), CGPoint(x: 20, y: 22), CGPoint(x: 28, y: 22)
        ], color: .white, width: 2.6)
        IconDrawing.drawLine(in: &context, through: [
            CGPoint(x: 25, y: 19), CGPoint(x: 28, y: 22), CGPoint(x: 25, y: 25)
        ], color: .white, width: 2.6)
    }

    private func drawControls(in context: inout GraphicsContext) {
        let panel = CGRect(x: 1, y: 6, width: 34, height: 24)
        IconDrawing.fillOutlined(
            in: &context, IconDrawing.roundedRect(panel), in: panel,
            top: IconDrawing.blue, bottom: IconDrawing.deepBlue, lineWidth: 1.8
        )
        for direction: CGFloat in [-1, 1] {
            let x = 18 + direction * 10
            IconDrawing.drawLine(in: &context, through: [
                CGPoint(x: x, y: 15), CGPoint(x: x + direction * 3, y: 18), CGPoint(x: x, y: 21)
            ], color: .white, width: 2.4)
        }
        let ring = Path(ellipseIn: CGRect(x: 11.5, y: 11.5, width: 13, height: 13))
        context.stroke(ring, with: .color(.white), lineWidth: 1.7)
        IconDrawing.drawDot(in: &context, at: CGPoint(x: 18, y: 18), radius: 3.4, color: IconDrawing.yellow)
    }

    private func drawMap(in context: inout GraphicsContext) {
        for (x, y, slope) in [(1.5, 9.0, -5.0), (12.5, 4.0, 5.0), (23.5, 9.0, -5.0)] {
            var fold = IconDrawing.polyline([
                CGPoint(x: x, y: y), CGPoint(x: x + 11, y: y + slope),
                CGPoint(x: x + 11, y: y + slope + 23), CGPoint(x: x, y: y + 23)
            ])
            fold.closeSubpath()
            IconDrawing.fillOutlined(
                in: &context, fold, in: fold.boundingRect,
                top: IconDrawing.green.opacity(slope > 0 ? 0.6 : 0.25), bottom: IconDrawing.green, lineWidth: 1.6
            )
        }
        IconDrawing.drawRoute(in: &context, through: [
            CGPoint(x: 6, y: 24), CGPoint(x: 17, y: 24), CGPoint(x: 17, y: 14), CGPoint(x: 28, y: 14)
        ], color: IconDrawing.blue, width: 3)
        IconDrawing.drawDot(in: &context, at: CGPoint(x: 28, y: 14), radius: 4, color: IconDrawing.red)
    }
}
