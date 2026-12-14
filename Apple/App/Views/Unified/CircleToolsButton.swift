import SwiftUI

struct CircleToolsButton: View {

    @Environment(CircleTools.self) var circleTools
    @Environment(Unifier.self) var unifier

    @AppStorage(wrappedValue: false, CircleTools.showsMapShortcutKey) var showsMapShortcut: Bool

    var body: some View {
        if showsMapShortcut {
            Menu {
                Button {
                    circleTools.open(.register, closing: unifier)
                } label: {
                    Label("CircleTools.Register", image: "BoothRegister")
                }
                Button {
                    circleTools.open(.cuts, closing: unifier)
                } label: {
                    Label("CircleTools.Cuts", image: "CircleCut")
                }
            } label: {
                Image("CircleBooth")
                    .font(.system(size: 18.0, weight: .regular))
                    .foregroundStyle(.primary)
                    .frame(width: 38.0, height: 38.0)
                    .padding(3.0)
                    .glassEffect(.regular.interactive(), in: .circle)
            } primaryAction: {
                circleTools.open(.register, closing: unifier)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("CircleTools.Title")
        }
    }
}
