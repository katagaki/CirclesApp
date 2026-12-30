import SwiftUI

struct NaviPictureInPictureSection: View {

    @AppStorage(wrappedValue: false, GuidePictureInPicture.isEnabledKey) var isEnabled: Bool
    @AppStorage("Guide.HasSeenPictureInPictureHelp") private var hasSeenHelp = false
    @State private var showsHelp = false

    var body: some View {
        Section {
            Toggle("Navi.PictureInPicture", isOn: $isEnabled)
                .onChange(of: isEnabled) {
                    if isEnabled && !hasSeenHelp { showsHelp = true }
                }
                .sheet(isPresented: $showsHelp) {
                    GuidePictureInPictureHelp()
                        .onAppear { hasSeenHelp = true }
                }
        } footer: {
            Text("Navi.PictureInPicture.Footer")
        }
    }
}
