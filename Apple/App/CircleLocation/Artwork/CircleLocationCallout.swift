import SwiftUI

struct CircleLocationCallout: View {
    let details: CircleLocationDetails
    let frame: CircleLocationFrame
    let cut: UIImage?

    var body: some View {
        let bubble = frame.bubble
        ZStack(alignment: .topLeading) {
            CircleLocationPin(frame: frame)
                .fill(gradient)
            RoundedRectangle(cornerRadius: CircleLocationPin.cornerRadius, style: .circular)
                .stroke(.white, lineWidth: 2)
                .frame(height: frame.callout.height)
            HStack(spacing: CircleLocationFrame.padding) {
                if let cut, let width = frame.cutWidth {
                    Image(uiImage: cut)
                        .resizable()
                        .scaledToFit()
                        .background(.white)
                        .frame(width: width, height: frame.detailsSize.height)
                }
                details
                    .frame(width: CircleLocationDetails.maxWidth, alignment: .leading)
                    .frame(width: frame.detailsSize.width, alignment: .leading)
                if case .overview(let size, let transform) = frame.entrance {
                    CircleLocationOverview(map: details.location.map, transform: transform)
                        .frame(width: size.width, height: size.height)
                        .padding(-CircleLocationFrame.overviewInset)
                }
            }
            .padding(CircleLocationFrame.padding)
        }
        .frame(width: bubble.width, height: bubble.height)
        .compositingGroup()
        .shadow(color: CircleLocationArtwork.ink.opacity(0.2), radius: 10, y: 5)
        .shadow(color: CircleLocationArtwork.ink.opacity(0.12), radius: 2, y: 1)
    }

    private var gradient: MeshGradient {
        let anchor = Float((frame.tip.x - frame.bubble.minX) / frame.bubble.width)
        let join = Float(frame.callout.height / frame.bubble.height)
        let sky = Color(red: 0.84, green: 0.94, blue: 1)
        let lilac = Color(red: 0.88, green: 0.86, blue: 1)
        return MeshGradient(width: 3, height: 4, points: [
            [0, 0], [0.58, 0], [1, 0],
            [0, 0.44], [0.44, 0.37], [1, 0.31],
            [0, join], [anchor, join], [1, join],
            [0, 1], [anchor, 1], [1, 1]
        ], colors: [
            sky, .white, lilac,
            .white, .white, .white,
            lilac, .white, sky,
            .white, .white, .white
        ])
    }
}
