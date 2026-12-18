import SwiftUI

struct LoginHero: View {
    var body: some View {
        Text("Login.Title")
            .font(.largeTitle.bold())
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
            .frame(maxWidth: .infinity)
            .background {
                LoginMapBackground()
            }
            .background(Color.onboardingHeroBackground.padding(.top, -1000))
    }
}
