import SwiftUI
import SwiftData

struct AddEventSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var venue: String = ""
    @State private var booth: String = ""
    @State private var selectedColor: String = Brand.paletteSwatches[0]
    @State private var draftDays: [DraftDay] = [
        DraftDay(date: Date(), label: String(localized: "Register.Event.FirstDay"))
    ]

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
            .navigationTitle("Register.Event.Add.Title")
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
        let event = BoothEvent(
            name: name.trimmingCharacters(in: .whitespaces),
            venue: venue.trimmingCharacters(in: .whitespaces),
            booth: booth.trimmingCharacters(in: .whitespaces),
            colorHex: selectedColor
        )
        for draft in draftDays {
            let day = BoothEventDay(date: draft.date, label: draft.label)
            event.days.append(day)
        }
        context.insert(event)
        try? context.save()
        dismiss()
    }
}
