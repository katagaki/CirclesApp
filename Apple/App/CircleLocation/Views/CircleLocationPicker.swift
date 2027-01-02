import AXiS
import SwiftUI

struct CircleLocationPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(Database.self) private var database

    let eventNumber: Int
    let customEvent: CustomEvent?

    @State private var search = ""
    @FocusState private var searching: Bool
    @State private var selection: CircleSummary?
    @State private var catalog: Catalog = .loading

    private enum Catalog {
        case loading
        case unavailable
        case ready(String, DataFetcher, CircleLocationEntrances)
    }

    var body: some View {
        NavigationSplitView {
            picker
                .navigationTitle("CircleTools.Location")
                .navigationBarTitleDisplayMode(.inline)
                .navigationSplitViewColumnWidth(min: 300, ideal: 350, max: 440)
                .toolbar {
                    if sizeClass == .compact { closeButton }
                }
        } detail: {
            Group {
                if let selection, case .ready(_, let fetcher, let entrances) = catalog {
                    CircleLocationPreview(
                        circle: selection, customEvent: customEvent, fetcher: fetcher, entrances: entrances
                    )
                    .id(selection)
                } else {
                    ContentUnavailableView {
                        Label("Location.Choose", image: CircleTool.location.iconName)
                    }
                }
            }
            .toolbar { closeButton }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var closeButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button(role: .close) { dismiss() }
        }
    }

    @ViewBuilder
    private var picker: some View {
        switch catalog {
        case .loading:
            ProgressView().task {
                guard let event = database.events().first(where: { $0.eventNumber == eventNumber }),
                      let connection = database.newReadOnlyTextConnection() else {
                    catalog = .unavailable
                    return
                }
                catalog = .ready(
                    event.name, DataFetcher(database: connection), CircleLocationEntrances(database: database)
                )
            }
        case .unavailable:
            ContentUnavailableView("Location.NoMap", systemImage: "map")
        case .ready(let name, let fetcher, _):
            let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
            CircleLocationResults(
                eventNumber: eventNumber, customEvent: customEvent, query: query, fetcher: fetcher,
                previewCurrent: sizeClass == .regular, selection: $selection
            )
            .searchable(
                text: $search, placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Circles.Search.Prompt"
            )
            .searchFocused($searching)
            .onChange(of: selection) {
                if selection != nil { searching = false }
            }
            .navigationSubtitle(name)
        }
    }
}
