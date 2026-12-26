import SwiftUI
import SwiftData

struct AddItemSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var event: BoothEvent

    @State private var name: String = ""
    @State private var sub: String = ""
    @State private var price: Int = 0
    @State private var photoData: Data?

    var body: some View {
        NavigationStack {
            Form {
                ItemFormSections(name: $name, sub: $sub, price: $price, photoData: $photoData)
            }
            .navigationTitle("Register.Item.Add.Title")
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
        let nextSort = (event.items.map(\.sortIndex).max() ?? -1) + 1
        let item = InventoryItem(
            name: name.trimmingCharacters(in: .whitespaces),
            sub: sub.trimmingCharacters(in: .whitespaces),
            price: price,
            photoData: photoData,
            sortIndex: nextSort
        )
        item.event = event
        event.items.append(item)
        context.insert(item)
        try? context.save()
        dismiss()
    }
}
