import AXiS
import SwiftUI

struct GuidePictureInPictureModifier: ViewModifier {

    @Environment(\.colorScheme) var colorScheme
    @Environment(\.scenePhase) var scenePhase
    @Environment(Database.self) var database
    @Environment(Navigator.self) var navigator

    @AppStorage(wrappedValue: false, GuidePictureInPicture.isEnabledKey) var isEnabled: Bool

    @State var pictureInPicture = GuidePictureInPicture()

    func body(content: Content) -> some View {
        content
            .background {
                GuidePictureInPictureSource(displayLayer: pictureInPicture.displayLayer)
                    .frame(
                        width: GuidePictureInPictureView.size.width,
                        height: GuidePictureInPictureView.size.height
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .task(id: isEnabled) {
                guard isEnabled, GuidePictureInPicture.isSupported else { return }
                await pictureInPicture.follow(navigator, database: database)
            }
            .onChange(of: scenePhase, initial: true) {
                guard scenePhase == .active else { return }
                pictureInPicture.colorScheme = colorScheme
                pictureInPicture.stop()
            }
            .onChange(of: colorScheme) {
                // The system flips the scheme in the background to take app switcher snapshots.
                guard scenePhase == .active else { return }
                pictureInPicture.colorScheme = colorScheme
            }
    }
}

extension View {
    func guidePictureInPicture() -> some View {
        modifier(GuidePictureInPictureModifier())
    }
}
