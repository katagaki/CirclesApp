import SwiftUI

struct MyCircleToolsShortcutPicker: View {
    @AppStorage(CircleTools.mapShortcutKey) private var mapShortcut: CircleTool?

    var body: some View {
        Menu {
            Picker("CircleTools.Shortcut", selection: $mapShortcut) {
                Text("CircleTools.Shortcut.None").tag(nil as CircleTool?)
                ForEach(CircleTool.allCases) { tool in
                    Text(tool.title).tag(tool)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            LabeledContent {
                HStack(spacing: 5) {
                    Text(mapShortcut?.title ?? "CircleTools.Shortcut.None")
                        .minimumScaleFactor(0.85)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.medium))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(.tint)
            } label: {
                MySettingsIconLabel(title: "CircleTools.Shortcut", image: Image("CircleBooth.fill"), color: .green)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
