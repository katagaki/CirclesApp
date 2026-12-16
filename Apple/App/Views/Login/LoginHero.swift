import SwiftUI

struct LoginHero: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                title.fixedSize()
                Spacer(minLength: 0)
                illustration
                    .scaleEffect(0.68)
                    .frame(width: 140, height: 66)
            }
            VStack(spacing: 12) {
                illustration
                title.multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(Color.onboardingHeroBackground.padding(.top, -1000))
    }

    private var title: some View {
        Text("Login.Title")
            .font(.largeTitle.bold())
            .accessibilityAddTraits(.isHeader)
    }

    private var illustration: some View {
        HStack(spacing: -10) {
            LoginHeroIcon(kind: .favorites, size: 62)
                .rotationEffect(.degrees(-14))
                .offset(y: 8)
            LoginHeroIcon(kind: .map, size: 96)
            LoginHeroIcon(kind: .buys, size: 64)
                .rotationEffect(.degrees(12))
                .offset(y: 10)
        }
        .shadow(color: .black.opacity(0.12), radius: 4, y: 4)
    }
}
