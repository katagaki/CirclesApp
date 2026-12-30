import SwiftUI

struct GuidePictureInPictureIcon: View {

    enum Kind {
        case float
        case restore
    }

    let kind: Kind

    var body: some View {
        Canvas { context, _ in
            let screen = CGRect(x: 1, y: 5, width: 32, height: 24)
            let window = CGRect(x: 16, y: 17, width: 19, height: 14)
            context.stroke(IconDrawing.roundedRect(screen), with: .color(IconDrawing.outline), lineWidth: 2)
            IconDrawing.fillOutlined(
                in: &context, IconDrawing.roundedRect(window), in: window,
                top: IconDrawing.blue, bottom: IconDrawing.deepBlue, lineWidth: 1.5
            )
            if kind == .restore {
                context.translateBy(x: 20, y: 27)
                context.rotate(by: .degrees(180))
            }
            IconDrawing.drawLine(
                in: &context, through: [CGPoint(x: 6, y: 10), CGPoint(x: 14, y: 17)],
                color: IconDrawing.green, width: 2.5
            )
            IconDrawing.drawLine(
                in: &context, through: [CGPoint(x: 8, y: 17), CGPoint(x: 14, y: 17), CGPoint(x: 14, y: 11)],
                color: IconDrawing.green, width: 2.5
            )
        }
        .frame(width: 36, height: 36)
        .accessibilityHidden(true)
    }
}
