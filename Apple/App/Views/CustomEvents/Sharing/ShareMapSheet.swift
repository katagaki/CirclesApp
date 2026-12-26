import SwiftUI

struct ShareMapSheet: View {

    @Environment(\.dismiss) var dismiss
    @Environment(CustomEventStore.self) var customEvents

    let event: CustomEvent

    @State private var includesCircles: Bool
    @State private var file: URL?
    @State private var fileSize: Int64 = 0
    @State private var errorMessage: String?
    @State private var thumbnails: [Int: UIImage] = [:]

    init(event: CustomEvent) {
        self.event = event
        _includesCircles = State(initialValue: event.sharedLink?.includesCircles ?? false)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(event.name) {
                    ForEach(event.maps) { map in
                        SharedMapRow(
                            map: map,
                            dayLabel: customEvents.dayLabel(for: map.dayID, in: event),
                            thumbnail: thumbnails[map.id]
                        )
                    }
                }
                if !event.circles.isEmpty {
                    Section {
                        Toggle("CustomEvents.Share.IncludeCircles.\(event.circles.count)", isOn: $includesCircles)
                    } footer: {
                        Text("CustomEvents.Share.CirclesFooter")
                    }
                }
                Section {
                    LabeledContent("CustomEvents.Share.FileSize") {
                        if file != nil {
                            Text(fileSize, format: .byteCount(style: .file))
                        } else if errorMessage == nil {
                            ProgressView()
                        }
                    }
                } footer: {
                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
                ShareMapLinkSection(eventID: event.id, file: file, includesCircles: includesCircles)
                if event.maps.contains(where: { !$0.spaces.isEmpty }) || event.galleryEntry != nil {
                    Section {
                        NavigationLink {
                            PublishMapView(eventID: event.id)
                        } label: {
                            Label("CustomEvents.Gallery.Publish", systemImage: "square.grid.2x2")
                        }
                    } footer: {
                        Text("CustomEvents.Gallery.Publish.Footer")
                    }
                }
            }
            .navigationTitle("CustomEvents.Share.Title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let file {
                        ShareLink(item: file)
                    } else {
                        ShareLink(item: "")
                            .disabled(true)
                    }
                }
            }
        }
        .task {
            for map in event.maps {
                thumbnails[map.id] = await customEvents.mapImage(for: map)?
                    .byPreparingThumbnail(ofSize: map.thumbnailSize)
            }
        }
        .task(id: includesCircles) {
            await prepareFile()
        }
        .onDisappear {
            discardFile()
        }
    }

    func prepareFile() async {
        discardFile()
        errorMessage = nil
        do {
            let url = try await customEvents.sharedMapWriter(for: event).write(includesCircles: includesCircles)
            guard !Task.isCancelled else {
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
                return
            }
            fileSize = Int64(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
            file = url
        } catch is CancellationError {
            return
        } catch {
            errorMessage = String(localized: "CustomEvents.Share.Error")
        }
    }

    func discardFile() {
        guard let url = file else { return }
        file = nil
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
}

private extension CustomMap {

    var thumbnailSize: CGSize {
        let scale = 192.0 / Double(max(imageWidth, imageHeight, 1))
        return CGSize(width: Double(imageWidth) * scale, height: Double(imageHeight) * scale)
    }
}
