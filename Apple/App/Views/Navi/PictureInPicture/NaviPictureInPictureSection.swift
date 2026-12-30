import SwiftUI

struct NaviPictureInPictureSection: View {

    @AppStorage(wrappedValue: false, GuidePictureInPicture.isEnabledKey) var isEnabled: Bool

    var body: some View {
        Section {
            Toggle("Navi.PictureInPicture", isOn: $isEnabled)
        } footer: {
            Text("Navi.PictureInPicture.Footer")
        }
    }
}
