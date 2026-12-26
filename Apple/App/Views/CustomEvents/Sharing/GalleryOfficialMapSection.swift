import PhotosUI
import SwiftUI

struct GalleryOfficialMapSection: View {

    let title: String?
    let maps: [SharedMapManifest.Map]
    let source: URL?
    let hasNoMatch: Bool
    let isMatching: Bool

    @Binding var isChoosingFiles: Bool
    @Binding var selectedPhotos: [PhotosPickerItem]

    var body: some View {
        Section {
            ForEach(maps, id: \.id) { map in
                LabeledContent {
                    Text("CustomEvents.Shared.Spaces.\(map.spaces.count)")
                } label: {
                    Text(map.name)
                }
            }
        } header: {
            Text(title ?? String(localized: "CustomEvents.Gallery.Missing"))
        }
        Section {
            if let source {
                Link(destination: source) {
                    Label("CustomEvents.Gallery.GetOfficial", systemImage: "safari")
                }
            }
            Button("CustomEvents.Import.File", systemImage: "doc") {
                isChoosingFiles = true
            }
            .disabled(isMatching)
            PhotosPicker(selection: $selectedPhotos, maxSelectionCount: 12, matching: .images) {
                Label("CustomEvents.Import.Photos", systemImage: "photo.on.rectangle")
            }
            .disabled(isMatching)
            if isMatching {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        } footer: {
            if hasNoMatch {
                Text("CustomEvents.Gallery.NoMatch")
                    .foregroundStyle(.red)
            } else {
                Text("CustomEvents.Gallery.OfficialFooter")
            }
        }
    }
}
