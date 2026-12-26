import ORBiT
import SwiftUI

struct BrowseGalleryAction: View {

    @Environment(\.openURL) var openURL
    @Environment(SharedBuysSession.self) var sharedBuys

    var onOpen: () -> Void = { }

    var body: some View {
        Button("CustomEvents.Gallery.Browse", systemImage: "square.grid.2x2") {
            onOpen()
            Task {
                if let url = await sharedBuys.mapGalleryRelay().galleryURL { openURL(url) }
            }
        }
    }
}
