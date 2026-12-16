import SwiftUI

/// Hand-drawn icons for the features listed on the login screen.
struct LoginHeroIcon: View {

    enum Kind {
        case circles
        case favorites
        case buys
    }

    let kind: Kind
    var size: CGFloat = 56.0

    var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            switch kind {
            case .circles: drawCircles(in: &context, side: side)
            case .favorites: drawFavorites(in: &context, side: side)
            case .buys: drawBuys(in: &context, side: side)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// A grid of circle cuts, one per favourite colour.
    func drawCircles(in context: inout GraphicsContext, side: CGFloat) {
        let colors: [(Color, Color)] = [
            (IconDrawing.red, IconDrawing.deepRed), (IconDrawing.orange, IconDrawing.deepOrange),
            (IconDrawing.yellow, IconDrawing.deepYellow), (IconDrawing.green, IconDrawing.deepGreen),
            (IconDrawing.cyan, IconDrawing.deepCyan), (IconDrawing.blue, IconDrawing.deepBlue),
            (IconDrawing.purple, IconDrawing.deepPurple), (IconDrawing.pink, IconDrawing.deepPink),
            (IconDrawing.gray, IconDrawing.deepGray)
        ]
        let cell: CGFloat = 0.26
        let gap: CGFloat = 0.07
        let start = (1.0 - cell * 3.0 - gap * 2.0) / 2.0
        for (index, color) in colors.enumerated() {
            let rect = CGRect(x: (start + CGFloat(index % 3) * (cell + gap)) * side,
                              y: (start + CGFloat(index / 3) * (cell + gap)) * side,
                              width: cell * side, height: cell * side)
            let path = Path(roundedRect: rect, cornerRadius: 0.07 * side, style: .continuous)
            IconDrawing.fillOutlined(in: &context, path, in: rect, top: color.0, bottom: color.1,
                                     lineWidth: side * 0.035)
        }
    }

    /// A starred circle in front of the rest.
    func drawFavorites(in context: inout GraphicsContext, side: CGFloat) {
        var back = context
        back.translateBy(x: side * 0.38, y: side * 0.36)
        back.rotate(by: .degrees(-10.0))
        let backRect = CGRect(x: -0.3 * side, y: -0.28 * side, width: 0.6 * side, height: 0.56 * side)
        let backPath = Path(roundedRect: backRect, cornerRadius: 0.1 * side, style: .continuous)
        IconDrawing.fillOutlined(in: &back, backPath, in: backRect,
                                 top: IconDrawing.green, bottom: IconDrawing.deepGreen,
                                 lineWidth: side * 0.04)
        let frontRect = CGRect(x: 0.3 * side, y: 0.3 * side, width: 0.64 * side, height: 0.64 * side)
        IconDrawing.fillOutlined(in: &context,
                                 Path(roundedRect: frontRect, cornerRadius: 0.12 * side, style: .continuous),
                                 in: frontRect, top: IconDrawing.red, bottom: IconDrawing.deepRed,
                                 lineWidth: side * 0.04)
        let star = starPath(center: CGPoint(x: frontRect.midX, y: frontRect.midY + 0.01 * side), radius: 0.22 * side)
        context.fill(star, with: .color(.white))
        context.stroke(star, with: .color(.white), style: StrokeStyle(lineWidth: side * 0.025, lineJoin: .round))
    }

    /// A bag for your list, with another behind it.
    func drawBuys(in context: inout GraphicsContext, side: CGFloat) {
        var back = context
        back.translateBy(x: side * 0.63, y: side * 0.48)
        back.rotate(by: .degrees(12.0))
        let backRect = CGRect(x: -0.25 * side, y: -0.38 * side, width: 0.5 * side, height: 0.76 * side)
        IconDrawing.drawBag(in: &back, rect: backRect,
                            body: IconDrawing.green, handle: IconDrawing.deepGreen)
        var front = context
        front.translateBy(x: side * 0.38, y: side * 0.54)
        front.rotate(by: .degrees(-8.0))
        let frontRect = CGRect(x: -0.27 * side, y: -0.42 * side, width: 0.54 * side, height: 0.82 * side)
        IconDrawing.drawBag(in: &front, rect: frontRect,
                            body: IconDrawing.orange, handle: IconDrawing.deepOrange)
    }

    func starPath(center: CGPoint, radius: CGFloat) -> Path {
        let points = (0..<10).map { index -> CGPoint in
            let angle = Double(index) * .pi / 5.0 - .pi / 2.0
            let distance = index.isMultiple(of: 2) ? radius : radius * 0.45
            return CGPoint(x: center.x + CGFloat(cos(angle)) * distance, y: center.y + CGFloat(sin(angle)) * distance)
        }
        var path = IconDrawing.polyline(points)
        path.closeSubpath()
        return path
    }
}
