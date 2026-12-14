import SwiftUI

struct CustomEventPickerButton: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(Unifier.self) var unifier

    var body: some View {
        Button {
            withAnimation(.smooth(duration: 0.25)) {
                unifier.presentedControlMenu = .customEvent
            }
        } label: {
            if let event = customEvents.activeEvent {
                Text(event.name)
                    .lineLimit(1)
                    .frame(minHeight: 34.0)
                    .contentShape(.rect)
            } else {
                HStack(spacing: 6.0) {
                    Image(systemName: "map")
                    Text("CustomEvents.SelectMap")
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14.0)
                .frame(height: 34.0)
            }
        }
        .buttonStyle(.plain)
    }
}
