import SwiftUI

struct CircleLocationResults: View {
    @Environment(Favorites.self) private var favorites
    @Environment(Mapper.self) private var mapper
    @Environment(Unifier.self) private var unifier
    @Environment(UserSelections.self) private var selections

    let eventNumber: Int
    let customEvent: CustomEvent?
    let query: String
    let fetcher: DataFetcher
    let previewCurrent: Bool
    @Binding var selection: CircleSummary?

    private struct Matches {
        let query: String
        var heading: LocalizedStringKey = "Location.Choose"
        var focus: [CircleSummary] = []
        var circles: [CircleSummary] = []
        var remaining: ArraySlice<Int> = []
    }

    @State private var matches: Matches?

    var body: some View {
        List(selection: $selection) {
            if let matches, matches.query == query {
                if !matches.focus.isEmpty {
                    Section("Location.Selected") {
                        ForEach(matches.focus) { CircleLocationRow(circle: $0, isSelected: selection == $0) }
                    }
                }
                if !matches.circles.isEmpty {
                    Section {
                        ForEach(matches.circles) { CircleLocationRow(circle: $0, isSelected: selection == $0) }
                        if let next = matches.remaining.first {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .task(id: next) { await showPage(of: matches) }
                        }
                    } header: {
                        if query.isEmpty { Text(matches.heading) }
                    }
                }
            }
        }
        .overlay {
            if let matches, matches.query == query {
                if matches.focus.isEmpty && matches.circles.isEmpty {
                    if query.isEmpty {
                        ContentUnavailableView(
                            "Location.Choose", systemImage: "magnifyingglass", description: Text("Location.Search")
                        )
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                }
            } else {
                ProgressView()
            }
        }
        .task(id: query) { await load() }
    }

    private func load() async {
        guard matches?.query != query else { return }
        if query.isEmpty {
            await showPage(of: suggestions())
        } else {
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            var ids = await fetcher.circles(containing: query)
            if ids.isEmpty, let placement = CirclePlacement.placements(in: query).first {
                ids = await fetcher.circles(at: placement)
            }
            await showPage(of: Matches(query: query, remaining: ids[...]))
        }
    }

    private func suggestions() async -> Matches {
        var result = Matches(query: query)
        var focus: [Int] = []
        if let ids = mapper.popoverData?.ids {
            focus = await fetcher.circles(withWebCatalogIDs: ids)
        }
        if let current = unifier.minimizedCircle, current.eventNumber == eventNumber, !focus.contains(current.id) {
            focus.insert(current.id, at: 0)
        }
        result.focus = await fetcher.circleSummaries(focus).filter { $0.eventNumber == eventNumber }
        let ids: [Int]
        if let customEvent {
            ids = customEvent.circles.map(\.id)
        } else {
            let saved = favorites.items?.map { $0.circle.webCatalogID } ?? []
            let favorites = saved.isEmpty ? [] : await fetcher.circles(withWebCatalogIDs: saved)
            if !favorites.isEmpty {
                result.heading = "ViewTitle.Favorites"
                ids = favorites
            } else {
                ids = await fetcher.circles(
                    inMap: selections.map?.id, withGenre: nil, inBlock: nil, onDay: selections.date?.id
                )
            }
        }
        result.remaining = ids.filter { !focus.contains($0) }[...]
        return result
    }

    private func showPage(of result: Matches) async {
        guard !Task.isCancelled else { return }
        var result = result
        let page = result.remaining.prefix(100)
        let rows = await fetcher.circleSummaries(Array(page))
        guard !Task.isCancelled else { return }
        if previewCurrent, matches == nil, selection == nil, result.focus.count == 1 {
            selection = result.focus.first
        }
        result.circles += rows.filter { $0.eventNumber == eventNumber }
        result.remaining = result.remaining.dropFirst(page.count)
        matches = result
    }
}
