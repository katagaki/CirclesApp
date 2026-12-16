import SwiftUI

struct MapImportButtons: View {
    @Environment(Unifier.self) private var unifier

    var body: some View {
        VStack(spacing: 10) {
            Button {
                unifier.pendingMapImportPicker = .file
            } label: {
                Label("CustomEvents.Import.File", systemImage: "doc.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            Button {
                unifier.pendingMapImportPicker = .photos
            } label: {
                Label("CustomEvents.Import.Photos", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .controlSize(.large)
        .frame(maxWidth: 260)
    }
}
