import SwiftUI

struct CustomMapImportActions: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(Unifier.self) var unifier

    let close: () -> Void

    var body: some View {
        VStack(spacing: 4.0) {
            if let event = customEvents.activeEvent {
                CustomEventShareAction(eventName: event.name) {
                    close()
                    unifier.share(event)
                }
            }

            Button {
                close()
                Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    unifier.pendingMapImportPicker = .file
                }
            } label: {
                Label("CustomEvents.Import.File", systemImage: "doc")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12.0)
                    .padding(.vertical, 10.0)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Button {
                close()
                Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    unifier.pendingMapImportPicker = .photos
                }
            } label: {
                Label("CustomEvents.Import.Photos", systemImage: "photo.on.rectangle")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12.0)
                    .padding(.vertical, 10.0)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            BrowseGalleryAction(onOpen: close)
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12.0)
                .padding(.vertical, 10.0)
                .contentShape(.rect)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, ControlMenuMetrics.padding - 4.0)
        .padding(.top, 8.0)
        .padding(.bottom, ControlMenuMetrics.padding - 4.0)
    }
}
