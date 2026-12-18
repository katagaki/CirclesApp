import SwiftUI

struct LoginFeatureRoute: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date.now

    private static let stops = [
        CGPoint(x: 25, y: 52), CGPoint(x: 94, y: 30),
        CGPoint(x: 163, y: 52), CGPoint(x: 232, y: 30)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || scenePhase != .active)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            let time = reduceMotion ? 5.6 : elapsed.truncatingRemainder(dividingBy: 6.6)
            Canvas { context, size in
                let scale = min(size.width / 256, size.height / 82)
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: scale, y: scale)
                context.translateBy(x: -128, y: -41)
                drawRoute(in: &context, time: time)
                for (index, point) in Self.stops.enumerated() {
                    guard let icon = context.resolveSymbol(id: index) else { continue }
                    let phase = (time - Double(index) * 1.6) / 0.8
                    let lift = pow(sin(.pi * min(1, max(0, phase))), 2)
                    var stop = context
                    stop.translateBy(x: point.x, y: point.y - lift * 4)
                    stop.scaleBy(x: 1 + lift * 0.14, y: 1 + lift * 0.14)
                    stop.draw(icon, at: .zero)
                }
            } symbols: {
                LoginHeroIcon(kind: .circles, size: 40).tag(0)
                LoginHeroIcon(kind: .favorites, size: 42).tag(1)
                LoginHeroIcon(kind: .buys, size: 42).tag(2)
                BoothRegisterOnboardingIcon(kind: .calculation, size: 40).tag(3)
            }
        }
        .accessibilityHidden(true)
    }

    private func drawRoute(in context: inout GraphicsContext, time: Double) {
        var route = Path()
        route.move(to: Self.stops[0])
        for (from, to) in zip(Self.stops, Self.stops.dropFirst()) {
            let middle = (from.x + to.x) / 2
            route.addArc(tangent1End: CGPoint(x: middle, y: from.y),
                         tangent2End: CGPoint(x: middle, y: to.y), radius: 8)
            route.addArc(tangent1End: CGPoint(x: middle, y: to.y), tangent2End: to, radius: 8)
            route.addLine(to: to)
        }
        context.stroke(route, with: .color(.secondary.opacity(0.45)),
                       style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 6]))

        let progress = min(1, max(0, (time - 0.4) / 4.8))
        let trail = route.trimmedPath(from: 0, to: progress)
        var ink = context
        ink.opacity = min(1, (6.6 - time) / 0.8)
        ink.stroke(trail, with: .color(IconDrawing.outline), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        ink.stroke(trail, with: .color(IconDrawing.blue), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        if let tip = trail.currentPoint {
            IconDrawing.drawDot(in: &ink, at: tip, radius: 5, color: IconDrawing.yellow)
        }
    }
}
