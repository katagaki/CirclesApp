import SwiftUI
import SwiftData

struct EditItemSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: InventoryItem
    var day: BoothEventDay

    @State private var name: String
    @State private var sub: String
    @State private var price: Int
    @State private var photoData: Data?
    @State private var stockInitial: Int

    init(item: InventoryItem, day: BoothEventDay) {
        self.item = item
        self.day = day
        _name = State(initialValue: item.name)
        _sub = State(initialValue: item.sub)
        _price = State(initialValue: item.price)
        _photoData = State(initialValue: item.photoData)
        _stockInitial = State(initialValue: item.stock(on: day)?.initial ?? 0)
    }

    var body: some View {
        NavigationStack {
            Form {
                ItemFormSections(name: $name, sub: $sub, price: $price, photoData: $photoData)

                Section("Register.Item.Edit.Stock") {
                    TextField("0", value: $stockInitial, format: .number)
                        .keyboardType(.numberPad)
                }
            }
            .navigationTitle("Register.Item.Edit.Title")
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
        item.name = name.trimmingCharacters(in: .whitespaces)
        item.sub = sub.trimmingCharacters(in: .whitespaces)
        item.price = price
        item.photoData = photoData
        if let stock = item.stock(on: day) {
            stock.initial = stockInitial
        } else if stockInitial > 0 {
            let stock = DailyStock(initial: stockInitial)
            stock.item = item
            stock.day = day
            context.insert(stock)
        }
        try? context.save()
        dismiss()
    }
}
