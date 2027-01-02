import SwiftUI

struct MyCircleToolsIconLabel: View {

    let tool: CircleTool

    private var color: Color {
        switch tool {
        case .register: .blue
        case .cuts: .purple
        case .location: .red
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            Image(tool.iconName)
                .symbolVariant(.fill)
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: 26))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(color.gradient, in: .rect(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            Text(tool == .cuts ? "CircleTools.Cuts.Grid" : tool.title)
                .font(.footnote.weight(.medium))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(tool.title)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }
}
