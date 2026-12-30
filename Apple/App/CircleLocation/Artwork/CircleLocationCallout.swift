import SwiftUI

struct CircleLocationCallout: View {
    let location: CircleLocation
    let date: Date
    let handle: String?
    let frame: CircleLocationFrame

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 14) {
                Text(verbatim: location.dayLabel(on: date))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(CircleLocationArtwork.blue, in: .capsule)
                    .layoutPriority(1)
                Text(verbatim: location.hall + " " + location.circle.spaceName)
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(CircleLocationArtwork.blue)
                    .truncationMode(.head)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            Text(verbatim: location.circle.name)
                .font(.system(size: 32, weight: .heavy, design: .rounded))
                .foregroundStyle(CircleLocationArtwork.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.45)
                .multilineTextAlignment(.center)
                .frame(maxHeight: handle == nil ? 60 : 53)
            if let handle {
                Text(verbatim: "@\(handle)")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(CircleLocationArtwork.ink.opacity(0.72))
            }
        }
        .padding(.horizontal, 20)
        .frame(width: frame.callout.width, height: frame.callout.height)
        .background(.white, in: .rect(cornerRadius: 24))
        .background(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 5)
                .fill(.white)
                .frame(width: 30, height: 30)
                .rotationEffect(.degrees(45))
                .offset(x: frame.tip.x - frame.callout.midX, y: 10)
        }
        .compositingGroup()
        .shadow(color: CircleLocationArtwork.ink.opacity(0.21), radius: 12, y: 6)
        .shadow(color: CircleLocationArtwork.ink.opacity(0.12), radius: 2, y: 1)
    }
}
