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
            if let entrance = frame.entrance {
                CircleLocationEntrance(map: location.map, placement: entrance)
                    .frame(width: entrance.rect.width, height: entrance.rect.height)
                    .position(x: entrance.rect.midX, y: entrance.rect.midY)
            }
            CircleLocationPin(frame: frame)
            CircleLocationCallout(location: location, date: date, handle: handle, frame: frame)
                .position(x: frame.callout.midX, y: frame.callout.midY)
            Text("Location.Title")
                .font(.system(size: 36, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.top, 23)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .overlay(alignment: .bottomTrailing) {
            Text(verbatim: "Made with CiRCLES")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Self.ink.opacity(0.42))
                .padding(.trailing, 22)
                .padding(.bottom, 16)
        }
        .clipped()
        .environment(\.colorScheme, .light)
    }

    func image() -> UIImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 2
        renderer.isOpaque = true
        return renderer.uiImage
    }
}
