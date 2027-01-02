import SwiftUI

struct CircleLocationEntrance: View {
    var body: some View {
        VStack(spacing: 2) {
            Circle()
                .fill(CircleLocationArtwork.blue)
                .strokeBorder(.white, lineWidth: 1.5)
                .frame(width: 14, height: 14)
            Text("Location.Entrance")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(CircleLocationArtwork.ink)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
