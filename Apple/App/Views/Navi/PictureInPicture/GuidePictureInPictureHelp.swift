import SwiftUI

struct GuidePictureInPictureHelp: View {

    @Environment(\.dismiss) var dismiss

    @AppStorage(wrappedValue: false, GuidePictureInPicture.isEnabledKey) private var isEnabled: Bool
    @AppStorage(wrappedValue: false, "Guide.HasSeenPictureInPictureHelp") var hasSeenOnboarding: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28.0) {
                GuidePictureInPictureExample()
                    .padding(.horizontal, 24.0)
                    .padding(.top, 16.0)
                    .padding(.bottom, 28.0)
                    .frame(maxWidth: .infinity)
                    .background {
                        Color.onboardingHeroBackground
                            .padding(.top, -1000.0)
                    }
                VStack(alignment: .leading, spacing: 8.0) {
                    Text("Navi.PictureInPicture")
                        .font(.largeTitle.weight(.bold))
                    Text("Navi.PictureInPicture.Subtitle")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 24.0)
                VStack(alignment: .leading, spacing: 22.0) {
                    OnboardingRow(
                        title: "Navi.PictureInPicture.Switch",
                        message: "Navi.PictureInPicture.Start"
                    ) {
                        GuidePictureInPictureIcon(kind: .float)
                    }
                    OnboardingRow(
                        title: "Navi.PictureInPicture.Tap",
                        message: "Navi.PictureInPicture.Try"
                    ) {
                        RouteOnboardingIcon(kind: .steps)
                    }
                    OnboardingRow(
                        title: "Navi.PictureInPicture.Return",
                        message: "Navi.PictureInPicture.Restore"
                    ) {
                        GuidePictureInPictureIcon(kind: .restore)
                    }
                }
                .padding(.horizontal, 24.0)
            }
            .padding(.bottom, 16.0)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                if isEnabled { hasSeenOnboarding = true }
                dismiss()
            } label: {
                Text("Route.SafetyAlert.GotIt")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6.0)
            }
            .buttonStyle(.glassProminent)
            .padding(.horizontal, 24.0)
            .padding(.bottom, 12.0)
        }
        .interactiveDismissDisabled(isEnabled && !hasSeenOnboarding)
    }
}
