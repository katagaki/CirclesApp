import SwiftUI
import SwiftData
import PhotosUI

struct AddItemSheet: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var event: BoothEvent

    @State private var name: String = ""
    @State private var sub: String = ""
    @State private var price: Int = 0
    @State private var photoData: Data?
    @State private var photosPickerItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("Register.Item.Add.Photo") {
                    HStack(spacing: 16) {
                        ItemThumbnail(name: name.isEmpty ? "?" : name, photoData: photoData, size: 56, cornerRadius: 14)
                        PhotosPicker(selection: $photosPickerItem, matching: .images) {
                            Label("Register.Item.Add.Photo.Choose", systemImage: "photo")
                        }
                        if photoData != nil {
                            Button(role: .destructive) {
                                photoData = nil
                                photosPickerItem = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onChange(of: photosPickerItem) { _, newValue in
                    Task {
                        if let data = try? await newValue?.loadTransferable(type: Data.self) {
                            photoData = data
                        }
                    }
                }

                Section("Register.Item.Add.Name") {
                    TextField("Register.Item.Add.Name.Placeholder", text: $name)
                }

                Section("Register.Item.Add.Sub") {
                    TextField("Register.Item.Add.Sub.Placeholder", text: $sub, axis: .vertical)
                        .lineLimit(1...2)
                }

                Section("Register.Item.Add.Price") {
                    HStack {
                        Text(currency.symbol)
                        TextField("0", value: currency.input($price), format: .number.precision(.fractionLength(currency == .yen ? 0 : 2)))
                            .keyboardType(currency == .yen ? .numberPad : .decimalPad)
                    }
                }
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
