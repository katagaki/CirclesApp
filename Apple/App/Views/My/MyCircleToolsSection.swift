import SwiftUI

struct MyCircleToolsSection: View {

    @Environment(CircleTools.self) var circleTools
    @Environment(Unifier.self) var unifier

    var body: some View {
        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 3)) {
                ForEach(CircleTool.allCases) { tool in
                    Button {
                        circleTools.open(tool, closing: unifier)
                    } label: {
                        MyCircleToolsIconLabel(tool: tool)
                    }
                    .buttonStyle(.plain)
                    .accessibilityShowsLargeContentViewer()
                }
            }
            .padding(.vertical, 8)
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            MyCircleToolsShortcutPicker()
        } header: {
            HStack(spacing: 6.0) {
                Text("CircleTools.Title")
                Text("CircleTools.Beta")
                    .font(.caption2.weight(.semibold))
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .fixedSize()
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5.0)
                    .padding(.vertical, 1.5)
                    .background(Color(.secondarySystemFill), in: .rect(cornerRadius: 4.5, style: .continuous))
            }
        }
    }
}
