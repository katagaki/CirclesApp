import SwiftUI
import PhotosUI

struct ItemFormSections: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @Binding var name: String
    @Binding var sub: String
    @Binding var price: Int
    @Binding var photoData: Data?

    @State private var photosPickerItem: PhotosPickerItem?

    var body: some View {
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
}
