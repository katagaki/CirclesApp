import SwiftUI
import SwiftData

struct ItemsSetupView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var hSize
    @Bindable var event: BoothEvent
    @Bindable var day: BoothEventDay
    @State private var selectedDayID: PersistentIdentifier?
    @State private var showAddItem = false
    @State private var editingItem: InventoryItem?
    @State private var searchText = ""

    var body: some View {
        Form {
            Section {
                Picker("Register.Items.Day", selection: $selectedDayID) {
                    ForEach(event.sortedDays, id: \.persistentModelID) { dayEntry in
                        Text(dayEntry.label).tag(dayEntry.persistentModelID as PersistentIdentifier?)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section {
                ForEach(filteredItems, id: \.id) { item in
                    Button {
                        editingItem = item
                    } label: {
                        ItemSetupRow(item: item, day: activeDay)
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { indexSet in
                    for idx in indexSet { delete(filteredItems[idx]) }
                }
                Button {
                    showAddItem = true
                } label: {
                    Label("Register.Items.Add", systemImage: "plus")
                }
                if hasPreviousDay {
                    Button {
                        copyFromPreviousDay()
                    } label: {
                        Label("Register.Items.Copy.Previous", systemImage: "arrow.counterclockwise")
                    }
                }
            } header: {
                Text("Register.Items.Section.Title")
            } footer: {
                Text("Register.Items.Section.Footer")
            }
        }
        .navigationTitle("Register.Items.Title")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: Text("Register.Items.Search.Prompt"))
        .toolbar {
            if hSize == .regular {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Register.Common.Add", systemImage: "plus") { showAddItem = true }
                }
            } else {
                DefaultToolbarItem(kind: .search, placement: .bottomBar)
                ToolbarSpacer(.fixed, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("Register.Common.Add", systemImage: "plus") { showAddItem = true }
                        .buttonBorderShape(.circle)
                        .buttonStyle(.glassProminent)
                }
            }
        }
        .sheet(isPresented: $showAddItem) {
            AddItemSheet(event: event)
        }
        .sheet(item: $editingItem) { item in
            EditItemSheet(item: item, day: activeDay)
        }
        .onAppear {
            if selectedDayID == nil { selectedDayID = day.persistentModelID }
        }
        .onChange(of: day.persistentModelID) { _, newValue in
            selectedDayID = newValue
        }
    }

    private var filteredItems: [InventoryItem] {
        let sorted = event.items.sorted(by: { $0.sortIndex < $1.sortIndex })
        guard !searchText.isEmpty else { return sorted }
        let query = searchText.lowercased()
        return sorted.filter { $0.name.lowercased().contains(query) || $0.sub.lowercased().contains(query) }
    }

    private var activeDay: BoothEventDay {
        event.sortedDays.first { $0.persistentModelID == selectedDayID } ?? day
    }

    private var hasPreviousDay: Bool {
        let sorted = event.sortedDays
        guard let idx = sorted.firstIndex(where: { $0.persistentModelID == activeDay.persistentModelID }) else { return false }
        return idx > 0
    }

    private func delete(_ item: InventoryItem) {
        // ReservationLine.item has no inverse, so SwiftData leaves it dangling and reading it crashes.
        for line in event.days.flatMap(\.reservations).flatMap(\.lines) where line.item?.id == item.id {
            line.item = nil
        }
        event.items.removeAll { $0.id == item.id }
        context.delete(item)
        try? context.save()
    }

    private func copyFromPreviousDay() {
        let sorted = event.sortedDays
        guard let idx = sorted.firstIndex(where: { $0.persistentModelID == activeDay.persistentModelID }),
              idx > 0 else { return }
        let previousDay = sorted[idx - 1]
        for item in event.items {
            guard let prevStock = item.stock(on: previousDay) else { continue }
            if let existing = item.stock(on: activeDay) {
                existing.initial = prevStock.initial
            } else {
                let stock = DailyStock(initial: prevStock.initial)
                stock.item = item
                stock.day = activeDay
                context.insert(stock)
            }
        }
    }
}
