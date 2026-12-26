import SwiftUI

struct EventFormSections: View {
    @Binding var name: String
    @Binding var venue: String
    @Binding var booth: String
    @Binding var draftDays: [DraftDay]
    @Binding var selectedColor: String

    var body: some View {
        Section("Register.Event.Add.Name") {
            TextField("Register.Event.Add.Name.Placeholder", text: $name)
        }
        Section("Register.Event.Add.Location") {
            TextField("Register.Event.Add.Venue.Placeholder", text: $venue)
            TextField("Register.Event.Add.Booth.Placeholder", text: $booth)
        }
        Section("Register.Event.Add.Days") {
            ForEach($draftDays) { $draft in
                HStack {
                    SwiftUI.DatePicker(draft.label, selection: $draft.date, displayedComponents: .date)
                    Button(role: .destructive) {
                        draftDays.removeAll { $0.id == draft.id }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.borderless)
                    .disabled(draftDays.count <= 1)
                    .disabled(hasRecords(draft))
                }
            }
            Button {
                let last = draftDays.last?.date ?? Date()
                guard let next = Calendar.current.date(byAdding: .day, value: 1, to: last) else { return }
                draftDays.append(DraftDay(date: next, label: String(localized: "Register.Event.Day \(draftDays.count + 1)")))
            } label: {
                Label("Register.Event.Add.Day.Add", systemImage: "plus")
            }
        }
        Section("Register.Event.Add.Color") {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 8),
                spacing: 12
            ) {
                ForEach(Brand.paletteSwatches, id: \.self) { hex in
                    Button {
                        selectedColor = hex
                    } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(height: 30)
                            .overlay(
                                Circle()
                                    .stroke(Color(hex: hex), lineWidth: 2)
                                    .padding(-3)
                                    .opacity(selectedColor == hex ? 1 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }

    // Days with sales data can't be removed; deleting would cascade their transactions
    private func hasRecords(_ draft: DraftDay) -> Bool {
        guard let day = draft.existing else { return false }
        return !day.transactions.isEmpty || !day.reservations.isEmpty
    }
}
