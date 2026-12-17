import SwiftUI

struct EventSidebarRow: View {
    let event: BoothEvent

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(event.color).frame(width: 8, height: 8)
            Text(event.name).lineLimit(1)
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}
