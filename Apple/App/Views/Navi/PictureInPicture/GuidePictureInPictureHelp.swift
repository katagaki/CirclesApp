import SwiftUI

struct GuidePictureInPictureHelp: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                GuidePictureInPictureExample()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                    .background {
                        Color.onboardingHeroBackground
                            .padding(.horizontal, -24)
                            .padding(.top, -1000)
                    }
                Text("Navi.PictureInPicture")
                    .font(.largeTitle.bold())
                OnboardingRow(title: "Navi.PictureInPicture.Switch", message: "Navi.PictureInPicture.Footer") {
                    Image(systemName: "pip.enter")
                        .font(.title2).foregroundStyle(.tint)
                }
                OnboardingRow(title: "Navi.PictureInPicture.Tap", message: "Navi.PictureInPicture.Try") {
                    Image(systemName: "hand.tap.fill")
                        .font(.title2).foregroundStyle(.tint)
                }
                OnboardingRow(title: "Navi.PictureInPicture.Return", message: "Navi.PictureInPicture.Restore") {
                    Image(systemName: "pip.exit")
                        .font(.title2).foregroundStyle(.tint)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                dismiss()
            } label: {
                Text("Route.SafetyAlert.GotIt")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
    }
}
