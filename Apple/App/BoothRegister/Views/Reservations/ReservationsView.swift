import SwiftUI
import SwiftData

struct ReservationsView: View {
    @Environment(\.horizontalSizeClass) private var hSize
    @Environment(\.modelContext) private var context
    @Bindable var event: BoothEvent
    @Bindable var day: BoothEventDay
    @State private var filter: PickupFilter = .pending
    @State private var showAdd = false
    @State private var editing: Reservation?
    @State private var pendingCancel: Reservation?
    @State private var searchText = ""

    enum PickupFilter: Hashable, CaseIterable {
        case pending, done, all

        var labelKey: LocalizedStringKey {
            switch self {
            case .pending: "Register.Reservations.Filter.Pending"
            case .done:    "Register.Reservations.Filter.Done"
            case .all:     "Register.Reservations.Filter.All"
            }
        }
    }

    var body: some View {
        Group {
            if filtered.isEmpty && !searchText.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else if filtered.isEmpty {
                ContentUnavailableView(
                    "Register.Reservations.Empty.Title",
                    systemImage: "person.2",
                    description: Text("Register.Reservations.Empty.Description")
                )
            } else {
                List {
                    ForEach(filtered, id: \.id) { res in
                        ReservationRow(res: res) { editing = res }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    pendingCancel = res
                                } label: {
                                    Label("Register.Reservations.Cancel", systemImage: "xmark.circle")
                                }
                            }
                    }
                }
            }
        }
        .navigationTitle("Register.Reservations.Title")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: Text("Register.Reservations.Search.Prompt"))
        .toolbar {
            if hSize == .regular {
                ToolbarItem(placement: .topBarTrailing) { filterMenu }
                ToolbarItem(placement: .topBarTrailing) { addButton }
            } else {
                ToolbarItem(placement: .bottomBar) { filterMenu }
                ToolbarSpacer(.fixed, placement: .bottomBar)
                DefaultToolbarItem(kind: .search, placement: .bottomBar)
                ToolbarSpacer(.fixed, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    addButton
                        .buttonBorderShape(.circle)
                        .buttonStyle(.glassProminent)
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            ReservationSheet(event: event, day: day)
        }
        .sheet(item: $editing) { res in
            ReservationSheet(event: event, day: day, reservation: res)
        }
        .alert(
            "Register.Reservations.Cancel.Confirm.Title",
            isPresented: Binding(
                get: { pendingCancel != nil },
                set: { if !$0 { pendingCancel = nil } }
            ),
            presenting: pendingCancel
        ) { res in
            Button("Register.Common.Yes", role: .destructive) {
                cancelReservation(res)
            }
            Button("Register.Common.No", role: .cancel) {}
        } message: { _ in
            Text("Register.Reservations.Cancel.Confirm.Message")
        }
    }

    private func cancelReservation(_ res: Reservation) {
        day.reservations.removeAll { $0.id == res.id }
        context.delete(res)
        try? context.save()
    }

    private var filterMenu: some View {
        Menu("Register.Reservations.Filter", systemImage: "line.3.horizontal.decrease") {
            Picker("Register.Reservations.Filter", selection: $filter) {
                Label("Register.Reservations.Filter.Pending", systemImage: "clock").tag(PickupFilter.pending)
                Label("Register.Reservations.Filter.Done", systemImage: "checkmark.circle").tag(PickupFilter.done)
                Label("Register.Reservations.Filter.All", systemImage: "list.bullet").tag(PickupFilter.all)
            }
            .pickerStyle(.inline)
            .labelsVisibility(.visible)
        }
    }

    private var addButton: some View {
        Button { showAdd = true } label: {
            Label("Register.Reservations.Add", systemImage: "plus")
        }
    }

    private var allCount: Int { day.reservations.count }
    private var pendingCount: Int { day.reservations.filter { !$0.pickedUp }.count }
    private var pickedCount: Int { day.reservations.filter { $0.pickedUp }.count }

    private var filtered: [Reservation] {
        let sorted = day.reservations.sorted { $0.createdAt < $1.createdAt }
        let scope: [Reservation] = {
            switch filter {
            case .pending: return sorted.filter { !$0.pickedUp }
            case .done:    return sorted.filter {  $0.pickedUp }
            case .all:     return sorted
            }
        }()
        guard !searchText.isEmpty else { return scope }
        let query = searchText.lowercased()
        return scope.filter {
            $0.name.lowercased().contains(query)
                || $0.handle.lowercased().contains(query)
                || $0.note.lowercased().contains(query)
                || $0.lines.contains { $0.displayName.lowercased().contains(query) }
        }
    }
}
