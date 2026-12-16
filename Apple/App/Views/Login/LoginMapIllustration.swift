import SwiftUI

struct LoginMapIllustration: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 144, size.height / 82)
            context.scaleBy(x: scale, y: scale)
            let paper = Color(white: 0.99)
            let ink = Color(red: 0.10, green: 0.16, blue: 0.29)
            let route = Color(red: 0.09, green: 0.37, blue: 0.98)
            let edges: [CGFloat] = [14, 52, 90, 128]
            let tops: [CGFloat] = [28, 17, 28, 17]
            let upper = edges.indices.map { CGPoint(x: edges[$0], y: tops[$0]) }
            let lower = upper.reversed().map { CGPoint(x: $0.x - 9, y: $0.y + 50) }
            var map = IconDrawing.polyline(upper + lower)
            map.closeSubpath()
            context.fill(map, with: .color(paper))
            let colors = [Color.mint, Color.indigo, Color.orange]
            for index in 0..<3 {
                var panel = context
                panel.translateBy(x: edges[index], y: tops[index])
                panel.concatenate(CGAffineTransform(a: 1, b: (tops[index + 1] - tops[index]) / 38,
                                                    c: -9.0 / 50, d: 1, tx: 0, ty: 0))
                let rect = CGRect(x: 0, y: 0, width: 38, height: 50)
                panel.fill(Path(rect), with: .color(colors[index].opacity(0.14)))
                for x in [5, 23] {
                    for y in [5, 15, 29, 39] {
                        let booth = CGRect(x: x, y: y, width: 10, height: 6)
                        panel.fill(Path(roundedRect: booth, cornerRadius: 1.5),
                                   with: .color(colors[index].opacity(0.45)))
                    }
                }
                if index > 0 {
                    panel.stroke(Path { path in
                        path.move(to: .zero)
                        path.addLine(to: CGPoint(x: 0, y: 50))
                    }, with: .color(ink.opacity(0.35)), lineWidth: 1.4)
                }
            }
            context.stroke(map, with: .color(ink), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
            let start = CGPoint(x: 24, y: 62)
            let path = IconDrawing.polyline([
                start, CGPoint(x: 28, y: 47), CGPoint(x: 48, y: 41),
                CGPoint(x: 67, y: 47), CGPoint(x: 65, y: 59),
                CGPoint(x: 84, y: 65), CGPoint(x: 105, y: 58), CGPoint(x: 108, y: 44)
            ])
            for (color, width) in [(paper, CGFloat(8)), (route, CGFloat(4.5))] {
                context.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            context.fill(Path(ellipseIn: CGRect(x: 17, y: 55, width: 14, height: 14)), with: .color(route))
            context.fill(Path(ellipseIn: CGRect(x: 21, y: 59, width: 6, height: 6)), with: .color(paper))
            var pin = Path()
            pin.move(to: CGPoint(x: 108, y: 46))
            pin.addCurve(to: CGPoint(x: 90, y: 20), control1: CGPoint(x: 103, y: 41), control2: CGPoint(x: 90, y: 30))
            pin.addArc(center: CGPoint(x: 108, y: 20), radius: 18, startAngle: .degrees(180),
                       endAngle: .degrees(360), clockwise: false)
            pin.addCurve(to: CGPoint(x: 108, y: 46), control1: CGPoint(x: 126, y: 30), control2: CGPoint(x: 113, y: 41))
            context.fill(pin, with: .linearGradient(Gradient(colors: [.pink, .red]),
                                                    startPoint: CGPoint(x: 108, y: 2), endPoint: CGPoint(x: 108, y: 46)))
            context.stroke(pin, with: .color(ink), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
            var star = context.resolve(Image(systemName: "star.fill"))
            star.shading = .color(.white)
            context.draw(star, in: CGRect(x: 97, y: 9, width: 22, height: 21))
            var sparkle = context.resolve(Image(systemName: "sparkle"))
            sparkle.shading = .color(.orange)
            context.draw(sparkle, in: CGRect(x: 12, y: 4, width: 15, height: 17))
            sparkle.shading = .color(.teal)
            context.draw(sparkle, in: CGRect(x: 127, y: 49, width: 13, height: 15))
        }
        .shadow(color: .black.opacity(0.12), radius: 3, y: 3)
        .accessibilityHidden(true)
    }
}
