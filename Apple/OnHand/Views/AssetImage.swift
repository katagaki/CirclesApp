import SwiftUI

struct AssetImage<Placeholder: View>: View {

    @Environment(OnHandStore.self) var store

    let url: () -> URL?
    @ViewBuilder let placeholder: () -> Placeholder

    @State var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                placeholder()
            }
        }
        .task(id: LoadID(assetsVersion: store.assetsVersion, url: url())) {
            await load()
        }
    }

    private struct LoadID: Equatable {
        let assetsVersion: Int
        let url: URL?
    }

    func load() async {
        let url = url()
        let loaded = await Task.detached(priority: .userInitiated) {
            OnHandAssets.image(at: url)
        }.value
        guard !Task.isCancelled else { return }
        image = loaded
    }
}

struct CircleCutImage: View {

    let circleID: Int
    var isCorporate: Bool = false

    var body: some View {
        AssetImage {
            OnHandAssets.circleCutURL(for: circleID, isCorporate: isCorporate)
        } placeholder: {
            RoundedRectangle(cornerRadius: 4.0)
                .fill(.quaternary)
                .aspectRatio(isCorporate ? 4.0 / 3.0 : 0.7, contentMode: .fit)
        }
        .clipShape(.rect(cornerRadius: 4.0))
    }
}
