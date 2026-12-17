import SwiftUI

struct EventSidebarRow: View {
    let event: BoothEvent

    var body: some View {
        HStack(spacing: 10) {
            BoothEventIcon(color: event.color, size: 30)
            Text(event.name).lineLimit(2)
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
