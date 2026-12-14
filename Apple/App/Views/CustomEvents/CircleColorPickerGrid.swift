import RADiUS
import SwiftUI

struct CircleColorPickerGrid: View {

    @Binding var selectedColor: WebCatalogColor

    private let colors: [WebCatalogColor] = WebCatalogColor.assignable
    private let columns = [
        GridItem(.adaptive(minimum: 42.0, maximum: 52.0), spacing: 10.0)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10.0) {
            ForEach(colors, id: \.self) { color in
                Button {
                    selectedColor = color
                } label: {
                    color.backgroundColor()
                        .aspectRatio(1.0, contentMode: .fit)
                        .clipShape(.circle)
                        .overlay {
                            Circle()
                                .stroke(Color.primary.opacity(0.25), lineWidth: 1.0)
                        }
                        .overlay {
                            if color.rawValue == selectedColor.rawValue {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(color.foregroundColor())
                                    .font(.headline)
                                    .fontWeight(.bold)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4.0)
    }
}
