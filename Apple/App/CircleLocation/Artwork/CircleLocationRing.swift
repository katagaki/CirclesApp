import SwiftUI

struct CircleLocationRing: Shape {
    static let borderWidth: CGFloat = 1.5

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 100
        func point(_ horizontal: CGFloat, _ vertical: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (horizontal - 50) * scale, y: rect.midY + (vertical - 50) * scale)
        }

        var path = Path()
        path.move(to: point(99, 44))
        path.addCurve(to: point(48, -2), control1: point(93, 9), control2: point(70, -4))
        path.addCurve(to: point(-5, 54), control1: point(17, 0), control2: point(-4, 22))
        path.addCurve(to: point(52, 104), control1: point(-6, 86), control2: point(22, 107))
        path.addCurve(to: point(103, 47), control1: point(83, 101), control2: point(107, 77))
        path.addCurve(to: point(66, -6), control1: point(100, 19), control2: point(85, -3))
        path.addCurve(to: point(98, 48), control1: point(81, 1), control2: point(96, 23))
        path.addCurve(to: point(51, 96), control1: point(100, 72), control2: point(79, 94))
        path.addCurve(to: point(3, 55), control1: point(25, 98), control2: point(4, 81))
        path.addCurve(to: point(48, 2), control1: point(2, 28), control2: point(21, 4))
        path.addCurve(to: point(98, 45), control1: point(72, 1), control2: point(92, 19))
        path.closeSubpath()
        return path
    }
}
