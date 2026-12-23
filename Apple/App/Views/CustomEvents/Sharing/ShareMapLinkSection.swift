import ORBiT
import SwiftUI

struct ShareMapLinkSection: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(SharedBuysSession.self) var sharedBuys

    let eventID: UUID
    let file: URL?
    let includesCircles: Bool

    @State private var expires: Date = CustomEventLink.defaultExpiry
    @State private var linkURL: URL?
    @State private var isWorking: Bool = false
    @State private var isConfirmingDeletion: Bool = false
    @State private var errorMessage: String?

    var sharedLink: CustomEventLink? {
        guard let link = customEvents.events.first(where: { $0.id == eventID })?.sharedLink,
              !link.isExpired else { return nil }
        return link
    }

    var body: some View {
        Section {
            if sharedLink != nil, let linkURL {
                JoinCodeImage(contents: linkURL.absoluteString)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8.0)
                ShareLink("CustomEvents.Share.Link.Send", item: linkURL)
            }
            SwiftUI.DatePicker(
                "CustomEvents.Share.Link.Expires",
                selection: $expires,
                in: CustomEventLink.expiryRange,
                displayedComponents: .date
            )
            Button {
                Task { await upload() }
            } label: {
                HStack {
                    Label(
                        sharedLink == nil ? "CustomEvents.Share.Link.Create" : "CustomEvents.Share.Link.Update",
                        systemImage: sharedLink == nil ? "link" : "arrow.trianglehead.2.clockwise"
                    )
                    if isWorking {
                        Spacer()
                        ProgressView()
                    }
                }
            }
            .disabled(isWorking || file == nil)
            if sharedLink != nil {
                Button("CustomEvents.Share.Link.Delete", systemImage: "trash", role: .destructive) {
                    isConfirmingDeletion = true
                }
                .foregroundStyle(.red)
                .disabled(isWorking)
                .confirmationDialog(
                    "CustomEvents.Share.Link.Delete.Message",
                    isPresented: $isConfirmingDeletion,
                    titleVisibility: .visible
                ) {
                    Button("CustomEvents.Share.Link.Delete", role: .destructive) {
                        Task { await delete() }
                    }
                }
            }
        } header: {
            Text("CustomEvents.Share.Link")
        } footer: {
            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            } else {
                Text(sharedLink == nil
                     ? "CustomEvents.Share.Link.CreateFooter"
                     : "CustomEvents.Share.Link.UpdateFooter")
            }
        }
        .task {
            guard let sharedLink else { return }
            expires = sharedLink.link.expires
            linkURL = await sharedBuys.mapLinkRelay().url(for: sharedLink.link.address)
        }
    }

    func upload() async {
        guard let file, let data = try? Data(contentsOf: file) else { return }
        var link = sharedLink?.link ?? MapLink(expires: expires)
        link.expires = CustomEventLink.endOfDay(expires)
        let newLink = CustomEventLink(link: link, includesCircles: includesCircles)
        await perform { relay in
            try await relay.upload(data, to: link)
            customEvents.setSharedLink(newLink, for: eventID)
            linkURL = relay.url(for: link.address)
        }
    }

    func delete() async {
        guard let link = sharedLink?.link else { return }
        await perform { relay in
            try await relay.delete(link)
            customEvents.setSharedLink(nil, for: eventID)
            linkURL = nil
        }
    }

    func perform(_ operation: (MapLinkRelay) async throws -> Void) async {
        isWorking = true
        errorMessage = nil
        do {
            try await operation(await sharedBuys.mapLinkRelay())
        } catch {
            errorMessage = SharedMapError(error).localizedDescription
        }
        isWorking = false
    }
}
