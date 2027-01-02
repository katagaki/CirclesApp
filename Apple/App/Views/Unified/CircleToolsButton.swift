import SwiftUI

struct CircleToolsButton: View {

    @Environment(CircleTools.self) var circleTools
    @Environment(Unifier.self) var unifier

    @AppStorage(CircleTools.mapShortcutKey) private var mapShortcut: CircleTool?

    var body: some View {
        if let mapShortcut {
            Menu {
                ForEach(CircleTool.allCases) { tool in
                    Button {
                        circleTools.open(tool, closing: unifier)
                    } label: {
                        Label { Text(tool.title) } icon: { tool.icon }
                    }
                }
            } label: {
                Image("CircleBooth")
                    .font(.system(size: 18.0, weight: .regular))
                    .foregroundStyle(.primary)
                    .frame(width: 38.0, height: 38.0)
                    .padding(3.0)
                    .glassEffect(.regular.interactive(), in: .circle)
            } primaryAction: {
                circleTools.open(mapShortcut, closing: unifier)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(mapShortcut.title)
        }
    }
}
