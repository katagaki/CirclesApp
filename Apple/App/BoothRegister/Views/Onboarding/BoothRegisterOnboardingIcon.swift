import SwiftUI

struct BoothRegisterOnboardingIcon: View {

    enum Kind {
        case inventory
        case visual
        case calculation
    }

    let kind: Kind
    var size: CGFloat = 36.0

    var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            switch kind {
            case .inventory: drawInventory(in: &context, side: side)
            case .visual: drawVisual(in: &context, side: side)
            case .calculation: drawCalculation(in: &context, side: side)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func drawInventory(in context: inout GraphicsContext, side: CGFloat) {
        let lw = side * 0.045
        let boxRect = CGRect(x: 0.08 * side, y: 0.16 * side, width: 0.66 * side, height: 0.68 * side)
        let box = Path(roundedRect: boxRect, cornerRadius: 0.14 * side, style: .continuous)
        IconDrawing.fillOutlined(
            in: &context, box, in: boxRect,
            top: IconDrawing.orange, bottom: IconDrawing.deepOrange, lineWidth: lw
        )
        IconDrawing.drawLine(
            in: &context,
            through: [CGPoint(x: 0.24 * side, y: 0.36 * side), CGPoint(x: 0.58 * side, y: 0.36 * side)],
            color: .white, width: side * 0.08
        )
        let badgeRect = CGRect(x: 0.48 * side, y: 0.48 * side, width: 0.44 * side, height: 0.44 * side)
        let badge = Path(ellipseIn: badgeRect)
        IconDrawing.fillOutlined(
            in: &context, badge, in: badgeRect,
            top: IconDrawing.green, bottom: IconDrawing.deepGreen, lineWidth: lw
        )
        IconDrawing.drawLine(
            in: &context,
            through: [
                CGPoint(x: 0.60 * side, y: 0.70 * side),
                CGPoint(x: 0.68 * side, y: 0.78 * side),
                CGPoint(x: 0.81 * side, y: 0.62 * side)
            ],
            color: .white, width: side * 0.075
        )
    }

    private func drawVisual(in context: inout GraphicsContext, side: CGFloat) {
        let lw = side * 0.045
        let tile = 0.38 * side
        let gap = 0.08 * side
        let origin = 0.08 * side
        let colors: [(Color, Color)] = [
            (IconDrawing.blue, IconDrawing.deepBlue),
            (IconDrawing.pink, IconDrawing.deepPink),
            (IconDrawing.purple, IconDrawing.deepPurple),
            (IconDrawing.teal, IconDrawing.deepTeal)
        ]
        for idx in 0..<4 {
            let row = CGFloat(idx / 2)
            let col = CGFloat(idx % 2)
            let rect = CGRect(
                x: origin + col * (tile + gap),
                y: origin + row * (tile + gap),
                width: tile,
                height: tile
            )
            let path = Path(roundedRect: rect, cornerRadius: 0.1 * side, style: .continuous)
            IconDrawing.fillOutlined(
                in: &context, path, in: rect,
                top: colors[idx].0, bottom: colors[idx].1, lineWidth: lw
            )
        }
    }

    private func drawCalculation(in context: inout GraphicsContext, side: CGFloat) {
        let lw = side * 0.045
        let bodyRect = CGRect(x: 0.14 * side, y: 0.06 * side, width: 0.72 * side, height: 0.88 * side)
        let body = Path(roundedRect: bodyRect, cornerRadius: 0.16 * side, style: .continuous)
        IconDrawing.fillOutlined(
            in: &context, body, in: bodyRect,
            top: IconDrawing.cyan, bottom: IconDrawing.deepCyan, lineWidth: lw
        )
        let screenRect = CGRect(x: 0.24 * side, y: 0.16 * side, width: 0.52 * side, height: 0.22 * side)
        let screen = Path(roundedRect: screenRect, cornerRadius: 0.06 * side, style: .continuous)
        context.fill(screen, with: .color(.white.opacity(0.92)))

        for row in 0..<2 {
            for col in 0..<3 {
                let cx = (0.30 + CGFloat(col) * 0.20) * side
                let cy = (0.56 + CGFloat(row) * 0.20) * side
                let r = 0.065 * side
                let dot = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
                context.fill(dot, with: .color(.white))
            }
        }
    }
}
