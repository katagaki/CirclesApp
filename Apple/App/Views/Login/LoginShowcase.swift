import SwiftUI

struct LoginShowcase: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || scenePhase != .active)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            let time = reduceMotion ? 2.3 : elapsed.truncatingRemainder(dividingBy: 10)
            Canvas { context, size in
                let scale = min(size.width / 240, size.height / 82)
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: scale, y: scale)
                context.translateBy(x: -120, y: -41)
                ShowcaseFrame(time: time).draw(in: context)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct ShowcaseFrame {
    let time: Double

    private func ease(_ start: Double, _ duration: Double) -> Double {
        let t = min(1, max(0, (time - start) / duration))
        return t * t * (3 - 2 * t)
    }

    private func pulse(_ start: Double, _ duration: Double) -> Double {
        sin(.pi * ease(start, duration))
    }

    func draw(in context: GraphicsContext) {
        let map = ease(2.65, 0.65)
        let drop = ease(5.55, 1.15)
        let reset = ease(9.1, 0.9)
        if map > 0 && drop < 1 { drawMap(context, visibility: map * (1 - ease(5.55, 0.55))) }
        if map < 1 || reset > 0 { drawCatalog(context, visibility: 1 - map + reset) }
        if drop < 1 {
            let select = ease(1.1, 0.5)
            let x = 120 + 84 * map - 136 * drop
            let y = 42 - 14 * map + 26 * drop - 23 * sin(.pi * drop)
            let scale = 1 + 0.17 * select + 0.1 * pulse(1.15, 0.55) - 0.55 * map + 0.1 * pulse(5.1, 0.45)
            drawCard(context, center: CGPoint(x: x, y: y), angle: 10 * sin(.pi * drop),
                     scale: scale, colors: (IconDrawing.red, IconDrawing.deepRed), symbol: "heart.fill",
                     favorite: ease(1.22, 0.35))
        }
        if time > 5.5 && reset < 1 { drawCheckout(context, reset: reset) }
    }

    private func drawCatalog(_ context: GraphicsContext, visibility: Double) {
        let covers = [
            (IconDrawing.purple, IconDrawing.deepPurple, "moon.stars.fill"),
            (IconDrawing.blue, IconDrawing.deepBlue, "bolt.fill"),
            (IconDrawing.green, IconDrawing.deepGreen, "leaf.fill"),
            (IconDrawing.orange, IconDrawing.deepOrange, "sun.max.fill")
        ]
        for (i, cover) in covers.enumerated() {
            let offset = Double(i < 2 ? i - 2 : i - 1)
            let spread = 1 - 0.21 * ease(0.15, 0.55) + 0.21 * ease(0.7, 0.65)
            let distance = abs(offset)
            let x = 120 + offset * 44 * spread * visibility
            let y = 42 + 5 * distance - 8 * pulse(0.18 * Double(i), 0.75)
            drawCard(context, center: CGPoint(x: x, y: y), angle: offset * 10 * spread,
                     scale: (1 - 0.12 * distance) * visibility, colors: (cover.0, cover.1), symbol: cover.2)
        }
        if time > 9.1 {
            drawCard(context, center: CGPoint(x: 120, y: 42), angle: 0, scale: visibility,
                     colors: (IconDrawing.red, IconDrawing.deepRed), symbol: "heart.fill")
        }
    }

    private func drawCard(_ context: GraphicsContext, center: CGPoint, angle: Double, scale: Double,
                          colors: (Color, Color), symbol: String, favorite: Double = 0) {
        guard scale > 0.01 else { return }
        var card = context
        card.translateBy(x: center.x, y: center.y)
        card.rotate(by: .degrees(angle))
        card.scaleBy(x: scale, y: scale)
        let rect = CGRect(x: -22, y: -28, width: 44, height: 56)
        IconDrawing.fillOutlined(in: &card, IconDrawing.roundedRect(rect), in: rect,
                                 top: colors.0, bottom: colors.1, lineWidth: 3)
        let size = 20 + 6 * favorite + 6 * pulse(1.25, 0.5) * favorite
        let mark = Image(systemName: favorite > 0.4 ? "star.fill" : symbol)
        var image = card.resolve(mark)
        image.shading = .color(.white)
        card.draw(image, in: CGRect(x: -size / 2, y: -size / 2 - 4, width: size, height: size))
        IconDrawing.drawLine(in: &card, through: [CGPoint(x: -10, y: 16), CGPoint(x: 10, y: 16)],
                             color: .white.opacity(0.8), width: 3)
        if favorite > 0 {
            let burst = pulse(1.35, 0.95)
            for side in [-1.0, 1.0] {
                for slope in [-0.55, 0, 0.55] {
                    IconDrawing.drawLine(in: &card, through: [CGPoint(x: side * 27, y: slope * 27),
                        CGPoint(x: side * (27 + 9 * burst), y: slope * (27 + 9 * burst))],
                        color: IconDrawing.orange.opacity(burst), width: 3)
                }
            }
        }
    }

    private func drawMap(_ context: GraphicsContext, visibility: Double) {
        var map = context
        map.opacity = visibility
        map.translateBy(x: 0, y: 20 * (1 - visibility))
        for x in [24, 46, 90, 112, 134, 178, 200] {
            for y in [8, 27, 46, 65] {
                if (x < 70 && y >= 46) || (x > 170 && y < 46) { continue }
                let booth = CGRect(x: x, y: y, width: 16, height: 11)
                map.fill(IconDrawing.roundedRect(booth), with: .color(.secondary.opacity(0.24)))
            }
        }
        let points = [CGPoint(x: 34, y: 57), CGPoint(x: 76, y: 57), CGPoint(x: 76, y: 42),
                      CGPoint(x: 164, y: 42), CGPoint(x: 164, y: 28), CGPoint(x: 204, y: 28)]
        let path = IconDrawing.polyline(points)
        map.stroke(path, with: .color(.secondary), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 7]))
        let trail = path.trimmedPath(from: 0, to: ease(3.2, 2.05))
        map.stroke(trail, with: .color(IconDrawing.outline), style: StrokeStyle(lineWidth: 8, lineJoin: .round))
        map.stroke(trail, with: .color(IconDrawing.blue), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
        let tip = trail.currentPoint ?? points[0]
        map.fill(Path(ellipseIn: CGRect(x: tip.x - 13, y: tip.y - 13, width: 26, height: 26)),
                 with: .color(IconDrawing.blue.opacity(0.2)))
        IconDrawing.drawDot(in: &map, at: tip, radius: 7, color: IconDrawing.blue)
        map.fill(Path(ellipseIn: CGRect(x: tip.x - 3, y: tip.y - 3, width: 6, height: 6)), with: .color(.white))
    }

    private func drawCheckout(_ context: GraphicsContext, reset: Double) {
        var bag = context
        bag.translateBy(x: -110 * reset, y: 75 * (1 - ease(5.5, 0.65)) + 5 * pulse(6.48, 0.45))
        IconDrawing.drawBag(in: &bag, rect: CGRect(x: 44, y: 18, width: 48, height: 58),
                            top: IconDrawing.orange, bottom: IconDrawing.deepOrange)
        let check = IconDrawing.polyline([CGPoint(x: 57, y: 53), CGPoint(x: 65, y: 61), CGPoint(x: 80, y: 44)])
        bag.stroke(check.trimmedPath(from: 0, to: ease(6.62, 0.43)), with: .color(.white),
                   style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))

        var till = context
        till.translateBy(x: 110 * reset, y: 80 * (1 - ease(6.22, 0.65)))
        let body = CGRect(x: 144, y: 9, width: 58, height: 65)
        IconDrawing.fillOutlined(in: &till, IconDrawing.roundedRect(body), in: body,
                                 top: IconDrawing.cyan, bottom: IconDrawing.deepBlue, lineWidth: 3)
        till.fill(IconDrawing.roundedRect(CGRect(x: 150, y: 16, width: 46, height: 20)), with: .color(.white))
        let count = (0..<3).filter { time >= 7.65 + Double($0) * 0.42 }.count
        let total = Text(verbatim: "¥\(count * 500)").font(.system(size: 14, weight: .heavy, design: .rounded))
        till.draw(total.foregroundStyle(.black), at: CGPoint(x: 173, y: 26))
        for i in 0..<6 {
            let key = CGRect(x: 152 + i % 3 * 15, y: 43 + i / 3 * 14, width: 12, height: 10)
            till.fill(IconDrawing.roundedRect(key), with: .color(i == 5 ? IconDrawing.yellow : .white))
        }
        for i in 0..<3 {
            let progress = ease(6.95 + Double(i) * 0.42, 0.7)
            guard progress > 0 && progress < 1 else { continue }
            let center = CGPoint(x: 93 + 55 * progress, y: 41 - 26 * sin(.pi * progress))
            IconDrawing.drawDot(in: &till, at: center, radius: 8, color: IconDrawing.yellow)
            till.draw(Text("¥").font(.system(size: 11, weight: .black)).foregroundStyle(.black), at: center)
        }
    }
}
