import SwiftUI

struct CircleLocationSky: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.32, green: 0.45, blue: 0.93),
                Color(red: 0.56, green: 0.75, blue: 1),
                Color(red: 0.74, green: 0.89, blue: 1)
            ],
            startPoint: .top, endPoint: .bottom
        )
        .overlay {
            Canvas { context, size in
                for point in [CGPoint(x: 0, y: 0), CGPoint(x: size.width, y: 0)] {
                    var edge = context
                    edge.translateBy(x: point.x, y: 0)
                    edge.scaleBy(x: point.x == 0 ? 1 : -1, y: 1)
                    var clouds = Path()
                    for rect in [
                        CGRect(x: -76, y: 40, width: 152, height: 152),
                        CGRect(x: 22, y: 82, width: 104, height: 104),
                        CGRect(x: 84, y: 117, width: 68, height: 68),
                        CGRect(x: -87, y: 471, width: 174, height: 174),
                        CGRect(x: 19, y: 522, width: 126, height: 126),
                        CGRect(x: 103, y: 562, width: 84, height: 84)
                    ] {
                        clouds.addEllipse(in: rect)
                    }
                    edge.fill(clouds, with: .color(.white.opacity(0.32)))
                }
            }
        }
    }
}
