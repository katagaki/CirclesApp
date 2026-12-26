import ORBiT
import SwiftUI

struct PublishMapView: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(SharedBuysSession.self) var sharedBuys

    let eventID: UUID

    @State private var address: String = ""
    @State private var eventDate: Date = .now
    @State private var review: GalleryListing.Review?
    @State private var listingURL: URL?
    @State private var isWorking: Bool = false
    @State private var isConfirmingRemoval: Bool = false
    @State private var errorMessage: String?
    @FocusState private var isEditingAddress: Bool

    var event: CustomEvent? {
        customEvents.events.first { $0.id == eventID }
    }

    var entry: CustomEventGalleryEntry? { event?.galleryEntry }

    var hasAreas: Bool {
        event?.maps.contains { !$0.spaces.isEmpty } == true
    }

    var source: URL? {
        let text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let url = URL(string: text.contains("://") ? text : "https://\(text)"),
              ["http", "https"].contains(url.scheme?.lowercased()),
              url.host()?.contains(".") == true else { return nil }
        return url
    }

    var body: some View {
        Form {
            if entry != nil {
                Section {
                    LabeledContent("CustomEvents.Gallery.Status") {
                        if let review {
                            Text(review.status.title)
                        } else if errorMessage == nil {
                            ProgressView()
                        }
                    }
                    if review?.isListed == true, let listingURL {
                        Link(destination: listingURL) {
                            Label("CustomEvents.Gallery.View", systemImage: "safari")
                        }
                    }
                }
            }
            Section {
                TextField("CustomEvents.Gallery.Source", text: $address, prompt: Text(verbatim: "https://"))
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isEditingAddress)
            } header: {
                Text("CustomEvents.Gallery.Source")
            } footer: {
                Text("CustomEvents.Gallery.Source.Footer")
            }
            Section {
                SwiftUI.DatePicker("CustomEvents.Gallery.Date", selection: $eventDate, displayedComponents: .date)
            }
            Section {
                Button {
                    Task { await publish() }
                } label: {
                    HStack {
                        Text(entry == nil ? "CustomEvents.Gallery.Submit" : "CustomEvents.Gallery.SubmitUpdate")
                        if isWorking {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(isWorking || source == nil || !hasAreas)
                if entry != nil {
                    Button("CustomEvents.Gallery.Remove", role: .destructive) {
                        isConfirmingRemoval = true
                    }
                    .foregroundStyle(.red)
                    .disabled(isWorking)
                    .confirmationDialog(
                        "CustomEvents.Gallery.Remove.Message",
                        isPresented: $isConfirmingRemoval,
                        titleVisibility: .visible
                    ) {
                        Button("CustomEvents.Gallery.Remove", role: .destructive) {
                            Task { await remove() }
                        }
                    }
                }
            } footer: {
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                } else {
                    Text("CustomEvents.Gallery.Submit.Footer")
                }
            }
        }
        .navigationTitle("CustomEvents.Gallery.Publish")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard let entry else { return }
            address = entry.source.absoluteString
            eventDate = entry.eventDate
            await perform { relay in
                try await refresh(entry.listing, from: relay)
            }
        }
    }

    func publish() async {
        guard let event, let source else { return }
        isEditingAddress = false
        let listing = entry?.listing ?? GalleryListing()
        let writer = GalleryMapWriter(event: event, mapImagesDirectory: customEvents.mapImagesURL)
        await perform { relay in
            try await relay.publish(try await writer.write(source: source, eventDate: eventDate), as: listing)
            customEvents.setGalleryEntry(
                CustomEventGalleryEntry(listing: listing, source: source, eventDate: eventDate), for: eventID
            )
            try await refresh(listing, from: relay)
        }
    }

    func remove() async {
        guard let listing = entry?.listing else { return }
        await perform { relay in
            try await relay.withdraw(listing)
            customEvents.setGalleryEntry(nil, for: eventID)
            review = nil
        }
    }

    func refresh(_ listing: GalleryListing, from relay: MapGalleryRelay) async throws {
        do {
            review = try await relay.review(of: listing)
            listingURL = relay.url(for: listing)
        } catch MapLinkError.notFound {
            customEvents.setGalleryEntry(nil, for: eventID)
        }
    }

    func perform(_ operation: (MapGalleryRelay) async throws -> Void) async {
        isWorking = true
        errorMessage = nil
        do {
            try await operation(await sharedBuys.mapGalleryRelay())
        } catch is CancellationError {
            errorMessage = nil
        } catch {
            errorMessage = SharedMapError(error).localizedDescription
        }
        isWorking = false
    }
}

private extension GalleryListing.Status {

    var title: LocalizedStringKey {
        switch self {
        case .pending: "CustomEvents.Gallery.Status.Pending"
        case .approved: "CustomEvents.Gallery.Status.Approved"
        case .rejected: "CustomEvents.Gallery.Status.Rejected"
        }
    }
}
