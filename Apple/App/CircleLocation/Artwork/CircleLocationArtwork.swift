import SwiftUI

struct CircleLocationArtwork: View {
    let location: CircleLocation
    let date: Date
    let handle: String?

    static let size = CGSize(width: 800, height: 600)
    static let ink = Color(red: 0.09, green: 0.17, blue: 0.37)
    static let blue = Color(red: 0.22, green: 0.36, blue: 0.85)
    static let red = Color(red: 0.94, green: 0.16, blue: 0.24)

    var body: some View {
        let frame = CircleLocationFrame(map: location.map, showsHandle: handle != nil)
        ZStack(alignment: .top) {
            CircleLocationSky()
            CircleLocationFloor(map: location.map, frame: frame)
            CircleLocationPin(frame: frame)
            CircleLocationCallout(location: location, date: date, handle: handle, frame: frame)
                .position(x: frame.callout.midX, y: frame.callout.midY)
            HStack(spacing: 19) {
                rays
                Text("Location.Title")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .tracking(1.5)
                rays.scaleEffect(x: -1)
            }
            .foregroundStyle(.white)
            .shadow(color: Self.ink.opacity(0.24), radius: 3, y: 3)
            .padding(.top, 23)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
        .environment(\.colorScheme, .light)
    }

    private var rays: some View {
        Path { path in
            path.move(to: CGPoint(x: 7, y: 0))
            path.addLine(to: CGPoint(x: 23, y: 10))
            path.move(to: CGPoint(x: 0, y: 22))
            path.addLine(to: CGPoint(x: 19, y: 23))
            path.move(to: CGPoint(x: 10, y: 42))
            path.addLine(to: CGPoint(x: 24, y: 35))
        }
        .stroke(style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        .frame(width: 24, height: 42)
    }

    func image() -> UIImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 2
        renderer.isOpaque = true
        return renderer.uiImage
    }
}
