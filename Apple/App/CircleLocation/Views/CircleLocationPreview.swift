import SwiftUI

struct CircleLocationPreview: View {
    let circle: CircleSummary
    let customEvent: CustomEvent?
    let fetcher: DataFetcher

    @State private var location: CircleLocation?
    @State private var unavailable = false

    var body: some View {
        Group {
            if let location {
                CircleLocationEditor(location: location, canEditDate: customEvent != nil)
            } else if unavailable {
                ContentUnavailableView(
                    "Location.NoSpace", systemImage: "mappin.slash", description: Text("Location.NoSpace.Description")
                )
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Location.Preview")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard location == nil else { return }
            let result = await fetcher.circleLocation(for: circle, customEvent: customEvent)
            guard !Task.isCancelled else { return }
            location = result
            unavailable = result == nil
        }
    }
}
