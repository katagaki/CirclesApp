import SwiftUI

struct LoginHero: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                title.fixedSize()
                Spacer(minLength: 0)
                LoginVenueIllustration()
                    .frame(width: 136, height: 78)
            }
            VStack(spacing: 8) {
                LoginVenueIllustration()
                    .frame(width: 144, height: 82)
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
