import SwiftUI
import SwiftData

struct IPadRootView: View {
    @Query(sort: \BoothEvent.createdAt, order: .forward) private var events: [BoothEvent]
    @State private var selectedEventID: PersistentIdentifier?
    @State private var selectedDayID: PersistentIdentifier?
    @State private var section: IPadSection = .register
    @State private var showAddEvent = false
    @State private var cart = CartStore()

    var body: some View {
        NavigationSplitView {
            IPadSidebar(
                selectedEventID: $selectedEventID,
                selectedDayID: $selectedDayID,
                section: $section,
                showAddEvent: $showAddEvent
            )
            .navigationSplitViewColumnWidth(min: 260, ideal: 280, max: 320)
        } detail: {
            NavigationStack { detail }
        }
        .navigationSplitViewStyle(.balanced)
        .sheet(isPresented: $showAddEvent) { AddEventSheet() }
        .onAppear { ensureSelection() }
        .onChange(of: events.map(\.persistentModelID)) { ensureSelection() }
        .onChange(of: currentEvent?.sortedDays.map(\.persistentModelID)) { ensureSelection() }
        .onChange(of: selectedEventID) {
            cart.clear()
            ensureSelection()
        }
        .onChange(of: selectedDayID) {
            cart.clear()
            ensureSelection()
        }
    }

    private func ensureSelection() {
        if currentEvent == nil {
            let preferred = events.first { $0.timing == .today }
                ?? events.first { $0.timing == .upcoming }
                ?? events.first
            selectedEventID = preferred?.persistentModelID
        }
        if currentDay == nil {
            selectedDayID = currentEvent?.sortedDays.first?.persistentModelID
        }
    }

    private var currentEvent: BoothEvent? {
        events.first { $0.persistentModelID == selectedEventID }
    }

    private var currentDay: BoothEventDay? {
        currentEvent?.sortedDays.first { $0.persistentModelID == selectedDayID }
    }

    @ViewBuilder
    private var detail: some View {
        if let event = currentEvent, let day = currentDay {
            switch section {
            case .register:     IPadRegisterView(event: event, day: day, cart: cart)
            case .items:        ItemsSetupView(event: event, day: day)
            case .transactions: IPadTransactionsView(event: event, day: day)
            case .reservations: ReservationsView(event: event, day: day)
            }
        } else {
            ContentUnavailableView(
                "Register.Events.Empty.Title",
                systemImage: "calendar",
                description: Text("Register.Events.Empty.Description")
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAddEvent = true } label: {
                        Label("Register.Events.Add", systemImage: "plus")
                    }
                }
            }
        }
    }
}
