import SwiftUI

struct MyCircleToolsSection: View {

    @Environment(CircleTools.self) var circleTools
    @Environment(Unifier.self) var unifier

    @AppStorage(wrappedValue: false, CircleTools.showsMapShortcutKey) var showsMapShortcut: Bool

    var body: some View {
        Section {
            Button {
                circleTools.open(.register, closing: unifier)
            } label: {
                MyCircleToolsIconLabel(title: "CircleTools.Register", image: "BoothRegister.fill", color: .blue)
            }
            .tint(.primary)
            Button {
                circleTools.open(.cuts, closing: unifier)
            } label: {
                MyCircleToolsIconLabel(title: "CircleTools.Cuts", image: "CircleCut.fill", color: .purple)
            }
            .tint(.primary)
            Toggle(isOn: $showsMapShortcut) {
                MyCircleToolsIconLabel(title: "CircleTools.ShowMapShortcut", image: "CircleBooth.fill", color: .green)
            }
        } header: {
            HStack(spacing: 6.0) {
                Text("CircleTools.Title")
                Text("CircleTools.Beta")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5.0)
                    .padding(.vertical, 1.5)
                    .background(Color(.secondarySystemFill), in: .rect(cornerRadius: 4.5, style: .continuous))
            }
        } footer: {
            Text("CircleTools.Footer")
        }
    }
}
