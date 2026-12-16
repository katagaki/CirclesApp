import SwiftUI

struct LoginHero: View {
    var body: some View {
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
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .background(Color.onboardingHeroBackground.padding(.top, -1000))
    }
}
