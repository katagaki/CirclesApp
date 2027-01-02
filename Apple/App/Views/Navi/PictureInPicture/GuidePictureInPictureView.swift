import SwiftUI

struct GuidePictureInPictureView: View {

    static let size = CGSize(width: 240.0, height: 240.0)

    let mapImage: UIImage?

    var body: some View {
        GuidePictureInPictureMap(mapImage: mapImage, topInset: GuidePictureInPictureDirections.height)
            .frame(width: Self.size.width, height: Self.size.height)
            .background(Color(uiColor: .systemBackground))
    }
}
