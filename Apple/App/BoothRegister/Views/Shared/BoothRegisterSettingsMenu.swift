import SwiftUI

struct BoothRegisterSettingsMenu: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @AppStorage("BoothRegister.ShowReceiptScreen") private var showReceiptScreen = true
    @AppStorage("BoothRegister.KeepScreenOn") private var keepScreenOn = false
    @State private var isOnboardingPresented = false

    var body: some View {
        Menu {
            Picker(selection: $currency) {
                ForEach(Currency.allCases) { option in
                    Text(option.labelKey).tag(option)
                }
            } label: {
                Text("Register.Settings.Currency")
            }
            .pickerStyle(.inline)
            .labelsVisibility(.visible)

            Toggle(isOn: $keepScreenOn) {
                Label("Register.Settings.KeepScreenOn", systemImage: "sun.max")
            }

            Toggle(isOn: $showReceiptScreen) {
                Label("Register.Settings.ShowReceiptScreen", systemImage: "checkmark.seal")
            }

            Section {
                Button {
                    isOnboardingPresented = true
                } label: {
                    Label("Register.Onboarding.Show", systemImage: "info.circle")
                }
            }
        } label: {
            Label("Register.Common.More", systemImage: "ellipsis")
        }
        .sheet(isPresented: $isOnboardingPresented) {
            BoothRegisterOnboardingView()
        }
    }
}
