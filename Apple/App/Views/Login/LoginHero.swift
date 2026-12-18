import SwiftUI

struct LoginHero: View {
    var body: some View {
        Text("Login.Title")
            .font(.largeTitle.bold())
            .multilineTextAlignment(.leading)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 156, alignment: .bottomLeading)
            .background {
                LoginMapBackground()
            }
            .background(Color.onboardingHeroBackground.padding(.top, -1000))
    }
}
