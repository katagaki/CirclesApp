import SwiftUI

struct CircleLocationArtwork: View {
    let details: CircleLocationDetails
    let frame: CircleLocationFrame
    let cut: UIImage?
    let message: String

    static let size = CGSize(width: 800, height: 600)
    static let ink = Color(red: 0.09, green: 0.17, blue: 0.37)
    static let blue = Color(red: 0.22, green: 0.36, blue: 0.85)
    static let red = Color(red: 0.94, green: 0.16, blue: 0.24)

    init(location: CircleLocation, date: Date, handle: String?, cut: UIImage?, message: String) {
        self.cut = cut
        self.message = message
        details = CircleLocationDetails(location: location, date: date, handle: handle)
        frame = CircleLocationFrame(
            map: location.map, showsHandle: handle != nil, detailsSize: details.size, cutSize: cut?.size
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            CircleLocationSky()
            CircleLocationFloor(map: details.location.map, frame: frame)
            if let marker = frame.entrance?.markerRect {
                CircleLocationEntrance()
                    .frame(width: marker.width, height: marker.height)
                    .position(x: marker.midX, y: marker.midY)
            }
            CircleLocationRing()
                .stroke(.white, style: StrokeStyle(lineWidth: CircleLocationRing.borderWidth, lineJoin: .round))
                .overlay { CircleLocationRing().fill(Self.red) }
                .frame(width: frame.ring.width, height: frame.ring.height)
                .compositingGroup()
                .shadow(color: Self.ink.opacity(0.22), radius: 3, y: 2)
                .position(x: frame.ring.midX, y: frame.ring.midY)
            CircleLocationCallout(details: details, frame: frame, cut: cut)
                .position(x: frame.bubble.midX, y: frame.bubble.midY)
            Text(verbatim: message)
                .font(.system(size: 36, weight: .heavy))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.25)
                .padding(.horizontal, 32)
                .padding(.top, 23)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .overlay(alignment: .bottomTrailing) {
            Text("Location.Watermark")
                .font(.system(size: 13, weight: .medium))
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
