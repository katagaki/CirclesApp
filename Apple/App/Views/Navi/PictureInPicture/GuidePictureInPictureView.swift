import SwiftUI

struct GuidePictureInPictureView: View {

    static let size = CGSize(width: 240.0, height: 240.0)

    let mapImage: UIImage?

    var body: some View {
        VStack(spacing: 0.0) {
            HStack(spacing: 10.0) {
                NaviStatusIcon(size: 40.0)
                NaviStatusTitle()
                    .font(.system(size: 16.0, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12.0)
            .frame(height: 72.0)
            GuidePictureInPictureMap(mapImage: mapImage)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color(uiColor: .systemBackground))
    }
}
