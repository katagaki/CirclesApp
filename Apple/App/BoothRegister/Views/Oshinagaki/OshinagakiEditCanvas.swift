import SwiftData
import SwiftUI

// Editable canvas: shows the image + each item's region rect with handles.
// Tap a region to select it; drag the center to move; drag any of the four
// corner handles to resize. Coordinates are stored in unit space (0..1).
struct OshinagakiEditCanvas: View {
    var imageData: Data?
    @Binding var regions: [PersistentIdentifier: CGRect]
    var items: [InventoryItem]
    @Binding var selectedItemID: PersistentIdentifier?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                background
                Color.black.opacity(0.3)

                ForEach(itemsWithRegions, id: \.persistentModelID) { item in
                    OshinagakiEditableRegion(
                        name: item.name,
                        region: Binding(
                            get: { regions[item.persistentModelID] ?? .zero },
                            set: { regions[item.persistentModelID] = $0 }
                        ),
                        canvasSize: geo.size,
                        isSelected: selectedItemID == item.persistentModelID
                    )
                    .onTapGesture {
                        selectedItemID = item.persistentModelID
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                selectedItemID = nil
            }
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color(.separator), lineWidth: 0.5)
            )
        }
        .aspectRatio(OshinagakiLayout.aspect(for: imageData), contentMode: .fit)
    }

    private var itemsWithRegions: [InventoryItem] {
        items.filter { regions[$0.persistentModelID] != nil }
    }

    @ViewBuilder
    private var background: some View {
        if let data = imageData, let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFit()
        } else {
            ZStack {
                StripedPlaceholder()
                Text("Register.Oshinagaki.Empty.TapToPick")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .background(.regularMaterial, in: Capsule())
            }
        }
    }
}
