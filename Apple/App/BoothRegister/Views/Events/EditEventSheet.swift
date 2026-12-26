import SwiftUI
import SwiftData

struct EditEventSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var event: BoothEvent

    @State private var name: String
    @State private var venue: String
    @State private var booth: String
    @State private var selectedColor: String
    @State private var draftDays: [DraftDay]

    init(event: BoothEvent) {
        self.event = event
        _name = State(initialValue: event.name)
        _venue = State(initialValue: event.venue)
        _booth = State(initialValue: event.booth)
        _selectedColor = State(initialValue: event.colorHex)
        _draftDays = State(initialValue: event.sortedDays.map {
            DraftDay(date: $0.date, label: $0.label, existing: $0)
        })
    }

    var body: some View {
        NavigationStack {
            Form {
                EventFormSections(
                    name: $name,
                    venue: $venue,
                    booth: $booth,
                    draftDays: $draftDays,
                    selectedColor: $selectedColor
                )
            }
            .navigationTitle("Register.Event.Edit.Title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm, action: save)
                        .accessibilityLabel("Register.Common.Save")
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        event.name = name.trimmingCharacters(in: .whitespaces)
        event.venue = venue.trimmingCharacters(in: .whitespaces)
        event.booth = booth.trimmingCharacters(in: .whitespaces)
        event.colorHex = selectedColor

        let removed = event.days.filter { day in
            !draftDays.contains { $0.existing === day }
        }
        for day in removed {
            context.delete(day)
        }
        for draft in draftDays {
            if let day = draft.existing {
                day.date = draft.date
            } else {
                event.days.append(BoothEventDay(date: draft.date, label: draft.label))
            }
        }
        try? context.save()
        dismiss()
    }
}
