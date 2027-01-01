import AXiS
import SwiftUI

struct CircleLocationPreview: View {
    @Environment(Database.self) private var database

    let circle: CircleSummary
    let customEvent: CustomEvent?
    let fetcher: DataFetcher
    let entrances: CircleLocationEntrances

    @State private var preview: Preview = .loading

    private enum Preview {
        case loading
        case ready(CircleLocation, UIImage?)
        case missing
        case failed
    }

    var body: some View {
        Group {
            switch preview {
            case .ready(let location, let cut):
                CircleLocationEditor(location: location, cut: cut, canEditDate: customEvent != nil)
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
            guard let location else {
                preview = .missing
                return
            }
            let cut = await database.circleImageAsync(for: location.circle.id)
            guard !Task.isCancelled else { return }
            preview = .ready(location, cut)
        } catch {
            guard !Task.isCancelled else { return }
            preview = .failed
        }
    }
}
