import SwiftUI
import SwiftData

enum IPadSection: Hashable, CaseIterable {
    case register, items, transactions, reservations
}

struct IPadSidebar: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BoothEvent.createdAt, order: .forward) private var events: [BoothEvent]
    @Binding var selectedEventID: PersistentIdentifier?
    @Binding var selectedDayID: PersistentIdentifier?
    @Binding var section: IPadSection
    @Binding var showAddEvent: Bool
    @State private var searchText = ""
    @State private var expandedEventID: PersistentIdentifier?
    @State private var pendingDelete: BoothEvent?
    @State private var isOnboardingPresented = false

    var body: some View {
        List {
            Section("Register.Events.Title") {
                ForEach(filteredEvents, id: \.persistentModelID) { event in
                    DisclosureGroup(isExpanded: expansion(for: event)) {
                        ForEach(subNavRows(for: event), id: \.id) { row in
                            let isCurrent = section == row.id
                                && selectedEventID == event.persistentModelID
                            Button {
                                selectedEventID = event.persistentModelID
                                section = row.id
                            } label: {
                                Label {
                                    Text(row.labelKey)
                                        .foregroundStyle(.primary)
                                        .fontWeight(isCurrent ? .semibold : .regular)
                                } icon: {
                                    Image(systemName: row.icon)
                                        .foregroundStyle(isCurrent ? Brand.tint : .secondary)
                                }
                                .badge(row.badge ?? 0)
                            }
                            .buttonStyle(.plain)
                        }
                    } label: {
                        EventSidebarRow(event: event, isLive: event.isLive)
                            .contextMenu {
                                ExportMenu(event: event, currentDay: exportDay(for: event))
                                Section {
                                    Button("Register.Event.Delete", systemImage: "trash", role: .destructive) {
                                        pendingDelete = event
                                    }
                                }
                            }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("CircleTools.Register")
        .searchable(text: $searchText, prompt: Text("Register.Common.Search"))
        .onChange(of: selectedEventID) { _, newID in
            if let event = events.first(where: { $0.persistentModelID == newID }) {
                selectedDayID = event.sortedDays.first?.persistentModelID
            }
        }
        .onAppear {
            if expandedEventID == nil { expandedEventID = selectedEventID }
        }
        .confirmationDialog(
            "Register.Event.Delete.Confirm.Title",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { event in
            Button("Register.Event.Delete", role: .destructive) {
                deleteEvent(event)
            }
            Button("Register.Common.Cancel", role: .cancel) {}
        } message: { _ in
            Text("Register.Event.Delete.Confirm.Message")
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(role: .confirm) { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Register.Onboarding.Show", systemImage: "questionmark") {
                    isOnboardingPresented = true
                }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                BoothRegisterSettingsMenu()
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddEvent = true } label: {
                    Label("Register.Events.Add", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isOnboardingPresented) {
            BoothRegisterOnboardingView()
        }
    }

    private func deleteEvent(_ event: BoothEvent) {
        if selectedEventID == event.persistentModelID {
            selectedEventID = nil
            selectedDayID = nil
        }
        if expandedEventID == event.persistentModelID {
            expandedEventID = nil
        }
        context.delete(event)
        try? context.save()
    }

    // Tapping an event toggles its expansion; only a sub-nav button navigates.
    private func expansion(for event: BoothEvent) -> Binding<Bool> {
        Binding(
            get: { expandedEventID == event.persistentModelID },
            set: { expanded in
                expandedEventID = expanded ? event.persistentModelID : nil
            }
        )
    }

    private var activeEvent: BoothEvent? {
        events.first { $0.persistentModelID == selectedEventID }
    }

    private var activeDay: BoothEventDay? {
        activeEvent?.sortedDays.first { $0.persistentModelID == selectedDayID }
    }

    // CSV exports the selected day; falls back to the event's first day for non-active rows.
    private func exportDay(for event: BoothEvent) -> BoothEventDay? {
        event.persistentModelID == selectedEventID ? activeDay : nil
    }

    private var filteredEvents: [BoothEvent] {
        guard !searchText.isEmpty else { return events }
        let query = searchText.lowercased()
        return events.filter {
            $0.name.lowercased().contains(query)
                || $0.venue.lowercased().contains(query)
                || $0.booth.lowercased().contains(query)
        }
    }

    private struct SubNavRow: Identifiable {
        let id: IPadSection
        let labelKey: LocalizedStringKey
        let icon: String
        let badge: Int?
    }

    private func subNavRows(for event: BoothEvent) -> [SubNavRow] {
        let day = event.persistentModelID == selectedEventID ? activeDay : event.sortedDays.first
        let txCount = day?.transactions.count
        let resCount = day?.reservations.count
        return [
            SubNavRow(id: .register, labelKey: "Register.POS.Title", icon: "cart", badge: nil),
            SubNavRow(id: .items, labelKey: "Register.Event.Detail.Items", icon: "bag", badge: event.items.count),
            SubNavRow(id: .transactions, labelKey: "Register.Event.Detail.Transactions.List", icon: "doc.text", badge: txCount),
            SubNavRow(id: .reservations, labelKey: "Register.Event.Detail.Reservations", icon: "person.2", badge: resCount)
        ]
    }
}

private struct EventSidebarRow: View {
    var event: BoothEvent
    var isLive: Bool

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(event.color).frame(width: 8, height: 8)
            Text(event.name).lineLimit(1)
            Spacer(minLength: 0)
            if isLive {
                Text("Register.Events.Live")
                    .font(.caption2.bold())
                    .foregroundStyle(.green)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.18), in: Capsule())
            }
        }
        .contentShape(Rectangle())
    }
}
