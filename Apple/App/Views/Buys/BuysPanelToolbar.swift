import SwiftUI

struct BuysPanelToolbar: View {
    @Environment(Unifier.self) private var unifier

    @Binding var scope: BuysScope
    @Binding var isOnboardingPresented: Bool

    var body: some View {
        PanelToolbar {
            if unifier.usesWidePanel {
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                BuysScopePicker(scope: $scope)
                    .controlSize(.large)
                    .frame(height: 44)
                Button {
                    isOnboardingPresented = true
                } label: {
                    Label("Buys.Onboarding.Open", systemImage: "questionmark")
                        .panelIcon()
                }
            }
            .frame(maxWidth: unifier.usesWidePanel ? 309 : nil)
        }
    }
}
