import SwiftUI

struct LoginHero: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                title.fixedSize()
                Spacer(minLength: 0)
                LoginFeatureRoute()
                    .frame(width: 136, height: 62)
            }
            VStack(spacing: 8) {
                LoginFeatureRoute()
                    .frame(width: 256, height: 82)
                title.multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(Color.onboardingHeroBackground.padding(.top, -1000))
    }

    private var title: some View {
        Text("Login.Title")
            .font(.largeTitle.bold())
            .accessibilityAddTraits(.isHeader)
    }
}
