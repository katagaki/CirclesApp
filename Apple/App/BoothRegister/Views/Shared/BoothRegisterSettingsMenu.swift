import SwiftUI
import SwiftData

struct BoothRegisterSettingsMenu: View {
    @Environment(\.modelContext) private var context
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @AppStorage("BoothRegister.ShowReceiptScreen") private var showReceiptScreen = true
    @AppStorage("BoothRegister.KeepScreenOn") private var keepScreenOn = false
    @State private var showSampleDataConfirm = false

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

            #if DEBUG
            Section {
                Button {
                    showSampleDataConfirm = true
                } label: {
                    Label("Register.Settings.CreateSampleData", systemImage: "sparkles")
                }
            }
            #endif
        } label: {
            Label("Register.Common.More", systemImage: "ellipsis")
        }
        #if DEBUG
        .confirmationDialog(
            "Register.Settings.CreateSampleData.Confirm.Title",
            isPresented: $showSampleDataConfirm,
            titleVisibility: .visible
        ) {
            Button("Register.Settings.CreateSampleData.Confirm.Action") {
                SampleData.populate(context: context)
            }
            Button("Register.Common.Cancel", role: .cancel) { }
        } message: {
            Text("Register.Settings.CreateSampleData.Confirm.Message")
        }
        #endif
    }
}
