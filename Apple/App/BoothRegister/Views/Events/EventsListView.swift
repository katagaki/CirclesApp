import SwiftUI
import SwiftData

struct EventsListView: View {
    @Query(sort: \BoothEvent.createdAt, order: .forward) private var events: [BoothEvent]
    @State private var showAdd = false
    @State private var isOnboardingPresented = false
    @State private var searchText = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("CircleTools.Register")
                .searchable(text: $searchText, prompt: Text("Register.Events.Search.Prompt"))
                .toolbarTitleDisplayMode(.inlineLarge)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Register.Onboarding.Show", systemImage: "questionmark") {
                            isOnboardingPresented = true
                        }
                    }
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    ToolbarItem(placement: .topBarTrailing) {
                        BoothRegisterSettingsMenu()
                    }
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(role: .confirm) { dismiss() }
                    }
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                    ToolbarSpacer(.fixed, placement: .bottomBar)
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button {
                            showAdd = true
                        } label: {
                            Label("Register.Events.Add", systemImage: "plus")
                        }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.circle)
                    }
                }
        }
        .sheet(isPresented: $showAdd) {
            AddEventSheet()
        }
        .sheet(isPresented: $isOnboardingPresented) {
            BoothRegisterOnboardingView()
        }
    }

    @ViewBuilder
    private var content: some View {
        if events.isEmpty {
            EventsEmptyState(onAdd: { showAdd = true })
        } else if filteredToday.isEmpty && filteredUpcoming.isEmpty && filteredPast.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else {
            List {
                if !filteredToday.isEmpty {
                    Section("Register.Events.Section.Today") {
                        ForEach(filteredToday) { event in
                            NavigationLink(value: event) {
                                EventRow(event: event, isLive: true)
                            }
                        }
                    }
                }
                if !filteredUpcoming.isEmpty {
                    Section("Register.Events.Section.Upcoming") {
                        ForEach(filteredUpcoming) { event in
                            NavigationLink(value: event) {
                                EventRow(event: event, isLive: false)
                            }
                        }
                    }
                }
                if !filteredPast.isEmpty {
                    Section("Register.Events.Section.Past") {
                        ForEach(filteredPast) { event in
                            NavigationLink(value: event) {
                                PastEventRow(event: event)
                            }
                        }
                    }
                }
            }
            .navigationDestination(for: BoothEvent.self) { event in
                EventDetailView(event: event)
            }
        }
    }

    private var filteredToday: [BoothEvent] {
        matchSearch(events.filter { $0.timing == .today })
    }

    private var filteredUpcoming: [BoothEvent] {
        matchSearch(events.filter { $0.timing == .upcoming })
    }

    private var filteredPast: [BoothEvent] {
        matchSearch(events.filter { $0.timing == .past })
    }

    private func matchSearch(_ src: [BoothEvent]) -> [BoothEvent] {
        guard !searchText.isEmpty else { return src }
        let query = searchText.lowercased()
        return src.filter {
            $0.name.lowercased().contains(query)
                || $0.venue.lowercased().contains(query)
                || $0.booth.lowercased().contains(query)
        }
    }
}
