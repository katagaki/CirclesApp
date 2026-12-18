import SwiftUI

struct EventRow: View {
    var event: BoothEvent

    var body: some View {
        HStack(spacing: 12) {
            BoothEventIcon(color: event.color)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.name)
                    .font(.headline)
                Text("\(event.venue) · \(event.booth)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}
