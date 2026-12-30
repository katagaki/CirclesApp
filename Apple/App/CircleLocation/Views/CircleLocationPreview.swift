import SwiftUI

struct CircleLocationPreview: View {
    let circle: CircleSummary
    let customEvent: CustomEvent?
    let fetcher: DataFetcher
    let entrances: CircleLocationEntrances

    @State private var preview: Preview = .loading

    private enum Preview {
        case loading
        case ready(CircleLocation)
        case missing
        case failed
    }

    var body: some View {
        Group {
            switch preview {
            case .ready(let location):
                CircleLocationEditor(location: location, canEditDate: customEvent != nil)
            case .missing:
                ContentUnavailableView("Location.NoSpace", systemImage: "mappin.slash")
            case .failed:
                ContentUnavailableView("Location.LoadError", systemImage: "map")
            case .loading:
                ProgressView().task { await load() }
            }
        }
        .navigationTitle("Location.Preview")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func load() async {
        do {
            let location = try await fetcher.circleLocation(
                for: circle, customEvent: customEvent, entrances: entrances
            )
            guard !Task.isCancelled else { return }
            preview = location.map(Preview.ready) ?? .missing
        } catch {
            guard !Task.isCancelled else { return }
            preview = .failed
        }
    }
}
