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
            Text("CircleTools.Title")
        } footer: {
            Text("CircleTools.Footer")
        }
    }
}
