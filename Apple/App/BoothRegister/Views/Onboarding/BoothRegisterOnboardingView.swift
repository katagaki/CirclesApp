import SwiftUI

struct BoothRegisterOnboardingView: View {

    @Environment(\.dismiss) private var dismiss

    @AppStorage(wrappedValue: false, "BoothRegister.HasSeenOnboarding") private var hasSeenOnboarding: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28.0) {
                BoothRegisterOnboardingHero()
                    .padding(.horizontal, 24.0)
                    .padding(.top, 16.0)
                    .padding(.bottom, 28.0)
                    .frame(maxWidth: .infinity)
                    .background {
                        Color.onboardingHeroBackground
                            .padding(.top, -1000.0)
                    }
                VStack(alignment: .leading, spacing: 8.0) {
                    Text("Register.Onboarding.Title")
                        .font(.largeTitle.weight(.bold))
                    Text("Register.Onboarding.Subtitle")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 24.0)
                VStack(alignment: .leading, spacing: 22.0) {
                    OnboardingRow(
                        title: "Register.Onboarding.Inventory.Title",
                        message: "Register.Onboarding.Inventory.Message"
                    ) {
                        BoothRegisterOnboardingIcon(kind: .inventory)
                    }
                    OnboardingRow(
                        title: "Register.Onboarding.Visual.Title",
                        message: "Register.Onboarding.Visual.Message"
                    ) {
                        BoothRegisterOnboardingIcon(kind: .visual)
                    }
                    OnboardingRow(
                        title: "Register.Onboarding.Calculation.Title",
                        message: "Register.Onboarding.Calculation.Message"
                    ) {
                        BoothRegisterOnboardingIcon(kind: .calculation)
                    }
                }
                .padding(.horizontal, 24.0)
            }
            .padding(.bottom, 16.0)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                hasSeenOnboarding = true
                dismiss()
            } label: {
                Text("Register.Onboarding.Start")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6.0)
            }
            .buttonStyle(.glassProminent)
            .padding(.horizontal, 24.0)
            .padding(.bottom, 12.0)
        }
        .interactiveDismissDisabled(!hasSeenOnboarding)
    }
}
