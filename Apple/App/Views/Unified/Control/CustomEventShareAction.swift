import SwiftUI

struct CustomEventShareAction: View {

    let eventName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("CustomEvents.Share.Named.\(eventName)", systemImage: "square.and.arrow.up")
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12.0)
                .padding(.vertical, 10.0)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
