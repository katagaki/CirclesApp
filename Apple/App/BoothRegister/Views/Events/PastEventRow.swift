import SwiftUI

struct PastEventRow: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    var event: BoothEvent

    var body: some View {
        LabeledContent {
            Text(currency.format(event.sortedDays.reduce(0) { $0 + $1.revenue }))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        } label: {
            HStack(spacing: 12) {
                BoothEventIcon(color: event.color)

                VStack(alignment: .leading, spacing: 2) {
                    Text(event.name)
                    Text(dateText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var dateText: String {
        let day = event.sortedDays.first?.date ?? Date()
        return "\(day.formatted(.dateTime.year().month())) · \(String(localized: "Register.Events.Completed"))"
    }
}
