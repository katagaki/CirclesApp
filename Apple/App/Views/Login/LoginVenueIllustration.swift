import SwiftUI

struct LoginVenueIllustration: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 160, size.height / 90)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -80, y: -45)

            let sky = Color(red: 0.55, green: 0.83, blue: 1)
            let blue = Color(red: 0.13, green: 0.46, blue: 0.98)
            let indigo = Color(red: 0.12, green: 0.22, blue: 0.59)
            let navy = Color(red: 0.06, green: 0.12, blue: 0.35)
            let sun = Path(ellipseIn: CGRect(x: 52, y: 2, width: 56, height: 56))
            context.fill(sun, with: .linearGradient(
                Gradient(colors: [Color(red: 1, green: 0.25, blue: 0.29), .orange]),
                startPoint: CGPoint(x: 80, y: 2), endPoint: CGPoint(x: 80, y: 50)
            ))

            for cloud in [CGRect(x: 32, y: 16, width: 36, height: 3),
                          CGRect(x: 94, y: 11, width: 24, height: 2)] {
                context.fill(Path(roundedRect: cloud, cornerRadius: 2), with: .color(.onboardingHeroBackground))
            }

            func face(_ points: [(CGFloat, CGFloat)]) -> Path {
                var path = IconDrawing.polyline(points.map { CGPoint(x: $0.0, y: $0.1) })
                path.closeSubpath()
                return path
            }

            let glass = CGRect(x: 46, y: 43, width: 68, height: 32)
            context.fill(Path(glass), with: .linearGradient(
                Gradient(colors: [indigo, sky]), startPoint: CGPoint(x: 80, y: 43), endPoint: CGPoint(x: 80, y: 75)
            ))
            for x in stride(from: 50, through: 110, by: 6) {
                context.fill(Path(CGRect(x: x, y: 43, width: 1, height: 32)), with: .color(.white.opacity(0.55)))
            }
            for y in stride(from: 49, through: 73, by: 6) {
                context.fill(Path(CGRect(x: 46, y: y, width: 68, height: 1)), with: .color(indigo.opacity(0.55)))
            }

            for mirrored in [false, true] {
                var tower = context
                if mirrored {
                    tower.translateBy(x: 160, y: 0)
                    tower.scaleBy(x: -1, y: 1)
                }
                tower.fill(Path(CGRect(x: 36, y: 51, width: 17, height: 24)), with: .color(navy))
                tower.fill(Path(CGRect(x: 36, y: 51, width: 9, height: 24)), with: .color(blue))
                tower.fill(face([(6, 23), (78, 33), (53, 59), (36, 59)]), with: .color(indigo))
                tower.fill(face([(6, 23), (45, 29), (45, 59), (36, 59)]), with: .linearGradient(
                    Gradient(colors: [sky, blue]), startPoint: CGPoint(x: 25, y: 24), endPoint: CGPoint(x: 45, y: 59)
                ))
                tower.fill(face([(45, 29), (78, 33), (53, 59), (45, 59)]), with: .linearGradient(
                    Gradient(colors: [blue, indigo]), startPoint: CGPoint(x: 60, y: 30), endPoint: CGPoint(x: 50, y: 59)
                ))
                tower.fill(face([(6, 23), (45, 29), (78, 33), (76, 36), (45, 32), (9, 27)]), with: .color(navy))
                tower.fill(face([(6, 23), (45, 29), (45, 32), (9, 27)]), with: .color(blue))
                tower.fill(face([(16, 64), (36, 61), (36, 75), (16, 75)]), with: .color(sky))
                tower.fill(face([(16, 64), (36, 61), (36, 64), (16, 67)]), with: .color(indigo))
            }

            context.fill(face([(55, 75), (64, 68), (96, 68), (105, 75)]), with: .color(navy))
            for (y, inset) in [(75, 8), (80, 23), (85, 56)] {
                let line = CGRect(x: inset, y: y, width: 160 - 2 * inset, height: 2)
                context.fill(Path(roundedRect: line, cornerRadius: 1), with: .color(colorScheme == .dark ? sky : indigo))
            }
        }
        .accessibilityHidden(true)
    }
}
