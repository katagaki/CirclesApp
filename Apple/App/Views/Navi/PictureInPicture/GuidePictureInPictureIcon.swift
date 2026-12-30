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
            case .float: drawFloat(in: &context)
            case .controls: drawControls(in: &context)
            case .restore: drawRestore(in: &context)
            }
        }
        .frame(width: 36, height: 36)
        .accessibilityHidden(true)
    }

    private func drawFloat(in context: inout GraphicsContext) {
        let screen = CGRect(x: 1.5, y: 2, width: 27.5, height: 26)
        IconDrawing.fillOutlined(
            in: &context, IconDrawing.roundedRect(screen), in: screen,
            top: IconDrawing.cyan.opacity(0.24), bottom: IconDrawing.blue.opacity(0.36), lineWidth: 1.7
        )
        let tiles: [(CGFloat, CGFloat, Color)] = [
            (5, 5.5, IconDrawing.orange),
            (12.5, 5.5, IconDrawing.green),
            (20, 5.5, IconDrawing.pink),
            (5, 13, IconDrawing.purple)
        ]
        for (x, y, color) in tiles {
            let tile = CGRect(x: x, y: y, width: 5, height: 5)
            context.fill(IconDrawing.roundedRect(tile), with: .color(color))
        }
        let window = CGRect(x: 12.5, y: 14, width: 22, height: 20)
        IconDrawing.fillOutlined(
            in: &context, IconDrawing.roundedRect(window), in: window,
            top: IconDrawing.blue, bottom: IconDrawing.deepBlue, lineWidth: 1.8
        )
        IconDrawing.drawLine(in: &context, through: [
            CGPoint(x: 19.5, y: 29), CGPoint(x: 19.5, y: 22), CGPoint(x: 28.5, y: 22)
        ], color: .white, width: 2.5)
        IconDrawing.drawLine(in: &context, through: [
            CGPoint(x: 25.5, y: 19), CGPoint(x: 28.5, y: 22), CGPoint(x: 25.5, y: 25)
        ], color: .white, width: 2.5)
    }

    private func drawControls(in context: inout GraphicsContext) {
        let panel = CGRect(x: 1.5, y: 5.5, width: 33, height: 25)
        IconDrawing.fillOutlined(
            in: &context, IconDrawing.roundedRect(panel), in: panel,
            top: IconDrawing.blue, bottom: IconDrawing.deepBlue, lineWidth: 1.8
        )
        let buttons: [(CGFloat, String)] = [
            (10.5, "gobackward.10"),
            (25.5, "goforward.10")
        ]
        for (cx, symbol) in buttons {
            let circle = Path(ellipseIn: CGRect(x: cx - 7, y: 11, width: 14, height: 14))
            context.fill(circle, with: .color(.black.opacity(0.32)))
            let label = Text(Image(systemName: symbol))
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(.white)
            context.draw(label, at: CGPoint(x: cx, y: 18))
        }
    }

    private func drawRestore(in context: inout GraphicsContext) {
        let screen = CGRect(x: 1.5, y: 2, width: 28.5, height: 26)
        IconDrawing.fillOutlined(
            in: &context, IconDrawing.roundedRect(screen), in: screen,
            top: IconDrawing.green, bottom: IconDrawing.deepGreen, lineWidth: 1.7
        )
        IconDrawing.drawLine(in: &context, through: [
            CGPoint(x: 15.5, y: 16), CGPoint(x: 7.5, y: 8)
        ], color: .white, width: 2.5)
        IconDrawing.drawLine(in: &context, through: [
            CGPoint(x: 7.5, y: 13.5), CGPoint(x: 7.5, y: 8), CGPoint(x: 13, y: 8)
        ], color: .white, width: 2.5)
        let window = CGRect(x: 18, y: 18.5, width: 16.5, height: 15)
        IconDrawing.fillOutlined(
            in: &context, IconDrawing.roundedRect(window), in: window,
            top: IconDrawing.blue, bottom: IconDrawing.deepBlue, lineWidth: 1.8
        )
    }
}
