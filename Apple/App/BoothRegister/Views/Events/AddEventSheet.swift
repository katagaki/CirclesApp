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
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 8), spacing: 12) {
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
        let event = BoothEvent(name: name, venue: venue, booth: booth, colorHex: selectedColor)
        for draft in draftDays {
            let day = BoothEventDay(date: draft.date, label: draft.label)
            event.days.append(day)
        }
        context.insert(event)
        try? context.save()
        dismiss()
    }
}

private struct DraftDay: Identifiable {
    let id = UUID()
    var date: Date
    var label: String
}
