import SwiftUI

struct CircleLocationCallout: View {
    let location: CircleLocation
    let date: Date
    let handle: String?
    let frame: CircleLocationFrame

    var body: some View {
        let bubble = frame.bubble
        let tag = frame.tag
        ZStack(alignment: .topLeading) {
            CircleLocationPin(frame: frame)
                .fill(gradient)
                .stroke(.white, style: StrokeStyle(lineWidth: 4.5, lineJoin: .round))
            details
            Text(verbatim: location.circle.spaceTag)
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.45)
                .frame(width: tag.width - 14, height: tag.height)
                .position(x: tag.midX - bubble.minX, y: tag.midY - bubble.minY)
        }
        .frame(width: bubble.width, height: bubble.height)
        .compositingGroup()
        .shadow(color: CircleLocationArtwork.ink.opacity(0.2), radius: 10, y: 5)
        .shadow(color: CircleLocationArtwork.ink.opacity(0.12), radius: 2, y: 1)
    }

    private var details: some View {
        VStack(spacing: 7) {
            HStack(spacing: 14) {
                Text(verbatim: location.dayLabel(on: date))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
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
        .padding(.horizontal, 20)
        .frame(width: frame.callout.width, height: frame.callout.height)
    }

    private var gradient: MeshGradient {
        let anchor = Float((frame.tag.midX - frame.bubble.minX) / frame.bubble.width)
        let join = Float(frame.callout.height / frame.bubble.height)
        let sky = Color(red: 0.84, green: 0.94, blue: 1)
        let lilac = Color(red: 0.88, green: 0.86, blue: 1)
        let blush = Color(red: 1, green: 0.81, blue: 0.86)
        let red = CircleLocationArtwork.red
        return MeshGradient(width: 3, height: 5, points: [
            [0, 0], [0.58, 0], [1, 0],
            [0, 0.44], [0.44, 0.37], [1, 0.31],
            [0, join], [anchor, join - 0.04], [1, join - 0.06],
            [0, 0.86], [anchor, join + 0.095], [1, 0.81],
            [0, 1], [anchor, 1], [1, 1]
        ], colors: [
            sky, .white, lilac,
            .white, .white, .white,
            lilac, blush, sky,
            CircleLocationArtwork.blue, Color(red: 0.88, green: 0.08, blue: 0.26), red,
            red, red, red
        ])
    }
}
