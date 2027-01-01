import SwiftUI

struct CircleLocationCallout: View {
    let location: CircleLocation
    let date: Date
    let handle: String?
    let frame: CircleLocationFrame

    var body: some View {
        let bubble = frame.bubble
        ZStack(alignment: .topLeading) {
            CircleLocationPin(frame: frame)
                .fill(gradient)
            RoundedRectangle(cornerRadius: CircleLocationPin.cornerRadius, style: .circular)
                .stroke(.white, lineWidth: 4.5)
                .frame(height: frame.callout.height)
            HStack(spacing: 20) {
                details
                    .padding(.horizontal, 8)
                    .padding(.top, handle == nil ? 4 : 2)
                if case .overview(let size, let transform) = frame.entrance {
                    CircleLocationOverview(map: location.map, transform: transform)
                        .frame(width: size.width, height: size.height)
                }
            }
            .padding(.horizontal, 12)
            .frame(width: frame.callout.width, height: frame.callout.height)
        }
        .frame(width: bubble.width, height: bubble.height)
        .compositingGroup()
        .shadow(color: CircleLocationArtwork.ink.opacity(0.2), radius: 10, y: 5)
        .shadow(color: CircleLocationArtwork.ink.opacity(0.12), radius: 2, y: 1)
    }

    private var details: some View {
        VStack(spacing: 9) {
            HStack(spacing: 14) {
                Text(verbatim: location.dayLabel(on: date))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.top, 5)
                    .padding(.bottom, 7)
                    .background(CircleLocationArtwork.blue, in: .capsule)
                    .layoutPriority(1)
                Text(verbatim: location.hall + " " + location.circle.spaceName)
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(CircleLocationArtwork.blue)
                    .truncationMode(.head)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            Text(verbatim: location.circle.name)
                .font(.system(size: 32, weight: .heavy))
                .foregroundStyle(CircleLocationArtwork.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.45)
                .multilineTextAlignment(.center)
                .frame(maxHeight: handle == nil ? 60 : 53)
            if let handle {
                Text(verbatim: "@\(handle)")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(CircleLocationArtwork.ink.opacity(0.82))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var gradient: MeshGradient {
        let anchor = Float((frame.tip.x - frame.bubble.minX) / frame.bubble.width)
        let join = Float(frame.callout.height / frame.bubble.height)
        let accent = join + (1 - join) * 0.4
        let sky = Color(red: 0.84, green: 0.94, blue: 1)
        let lilac = Color(red: 0.88, green: 0.86, blue: 1)
        let red = CircleLocationArtwork.red
        return MeshGradient(width: 3, height: 5, points: [
            [0, 0], [0.58, 0], [1, 0],
            [0, 0.44], [0.44, 0.37], [1, 0.31],
            [0, join], [anchor, join], [1, join],
            [0, accent], [anchor, accent], [1, accent],
            [0, 1], [anchor, 1], [1, 1]
        ], colors: [
            sky, .white, lilac,
            .white, .white, .white,
            lilac, .white, sky,
            CircleLocationArtwork.blue, Color(red: 0.88, green: 0.08, blue: 0.26), red,
            red, red, red
        ])
    }
}
