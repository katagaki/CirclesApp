import SwiftUI
import SwiftData
import PhotosUI

struct OshinagakiEditView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Bindable var event: BoothEvent

    @State private var photosPick: PhotosPickerItem?
    @State private var selectedItemID: PersistentIdentifier?

    @State private var imageData: Data?
    @State private var regions: [PersistentIdentifier: CGRect]

    init(event: BoothEvent) {
        self.event = event
        _imageData = State(initialValue: event.oshinagakiImage)
        _regions = State(initialValue: Self.savedRegions(of: event))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                OshinagakiEditCanvas(
                    imageData: imageData,
                    regions: $regions,
                    items: event.items,
                    selectedItemID: $selectedItemID
                )

                Divider()

                itemPicker
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Register.Oshinagaki.Edit.Title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    PhotosPicker(selection: $photosPick, matching: .images) {
                        Label("Register.Oshinagaki.Edit.Image.Change", systemImage: "photo")
                    }
                    Menu {
                        Button("Register.Oshinagaki.Edit.Region.Delete", systemImage: "trash", role: .destructive) {
                            deleteSelectedRegion()
                        }
                        .disabled(selectedItemID == nil)
                        Button("Register.Oshinagaki.Edit.Clear", systemImage: "trash.slash", role: .destructive) {
                            clearAllRegions()
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                }
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .confirm) {
                        event.oshinagakiImage = imageData
                        for item in event.items {
                            item.regionRect = regions[item.persistentModelID] ?? .zero
                        }
                        try? context.save()
                        dismiss()
                    }
                    .accessibilityLabel("Register.Common.Done")
                }
            }
            .onChange(of: photosPick) { _, newValue in
                Task { await loadPhoto(newValue) }
            }
            .interactiveDismissDisabled(hasChanges)
        }
    }

    private static func savedRegions(of event: BoothEvent) -> [PersistentIdentifier: CGRect] {
        Dictionary(uniqueKeysWithValues: event.items.filter(\.hasRegion).map { ($0.persistentModelID, $0.regionRect) })
    }

    private var hasChanges: Bool {
        regions != Self.savedRegions(of: event) || imageData != event.oshinagakiImage
    }

    private var itemPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(event.items.sorted(by: { $0.sortIndex < $1.sortIndex }), id: \.persistentModelID) { item in
                    Button {
                        selectItem(item)
                    } label: {
                        VStack(spacing: 4) {
                            ZStack(alignment: .bottomTrailing) {
                                ItemThumbnail(name: item.name, photoData: item.photoData, size: 56, cornerRadius: 12)
                                if regions[item.persistentModelID] != nil {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.white, .green)
                                        .background(Color(.systemBackground), in: Circle())
                                        .offset(x: 4, y: 4)
                                }
                            }
                            Text(item.name)
                                .font(.caption2)
                                .lineLimit(1)
                                .frame(maxWidth: 70)
                        }
                        .padding(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(selectedItemID == item.persistentModelID ? Brand.tint : .clear, lineWidth: 2)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(.systemBackground))
    }

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        defer { photosPick = nil }
        if let data = try? await item.loadTransferable(type: Data.self) {
            imageData = data
        }
    }

    private func selectItem(_ item: InventoryItem) {
        if regions[item.persistentModelID] == nil {
            regions[item.persistentModelID] = CGRect(x: 0.35, y: 0.4, width: 0.30, height: 0.20)
        }
        selectedItemID = item.persistentModelID
    }

    private func deleteSelectedRegion() {
        if let id = selectedItemID { regions[id] = nil }
        selectedItemID = nil
    }

    private func clearAllRegions() {
        regions.removeAll()
        selectedItemID = nil
    }
}
