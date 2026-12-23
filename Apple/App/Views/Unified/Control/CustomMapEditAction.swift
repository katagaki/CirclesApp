import SwiftUI

struct CustomMapEditAction: View {

    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("CustomEvents.Editor.Title", systemImage: "square.and.pencil")
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, ControlMenuMetrics.padding + 8.0)
                .padding(.vertical, 14.0)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
