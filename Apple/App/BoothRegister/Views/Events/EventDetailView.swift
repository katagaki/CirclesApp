import SwiftUI
import SwiftData

struct EventDetailView: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var event: BoothEvent
    @State private var selectedDayID: PersistentIdentifier?
    @State private var showEditEvent = false
    @State private var showDeleteConfirm = false

    var body: some View {
        Form {
            Section {
                Picker("Register.Event.Detail.Day", selection: $selectedDayID) {
                    ForEach(event.sortedDays, id: \.persistentModelID) { day in
                        Text(day.label).tag(day.persistentModelID as PersistentIdentifier?)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if let day = currentDay {
                Section("Register.Event.Detail.Today") {
                    HStack(spacing: 0) {
                        VStack(spacing: 6) {
                            Text(currency.format(day.revenue))
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .fontDesign(.rounded)
                                .monospacedDigit()
                                .frame(maxHeight: .infinity)
                            Text("Register.Event.Detail.Revenue")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        VStack(spacing: 6) {
                            Text("\(day.transactions.count)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .fontDesign(.rounded)
                                .monospacedDigit()
                                .frame(maxHeight: .infinity)
                            Text("Register.Event.Detail.Transactions")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .stroke(Color.orange.opacity(0.35), lineWidth: 5)
                                Circle()
                                    .trim(
                                        from: 0,
                                        to: day.stockTotal > 0 ? CGFloat(day.stockLeft) / CGFloat(day.stockTotal) : 1
                                    )
                                    .stroke(Brand.tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                Text("\(day.stockLeft)")
                                    .font(.caption2)
                                    .fontWeight(.semibold)
                                    .fontDesign(.rounded)
                                    .monospacedDigit()
                            }
                            .frame(width: 44, height: 44)
                            Text("Register.Event.Detail.Stock.Remaining")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(.vertical, 8)
                }

                Section("Register.Event.Detail.Modes") {
                    NavigationLink(value: EventDetailRoute.register(day)) {
                        Label("Register.POS.Title", systemImage: "cart")
                    }
                }

                Section("Register.Event.Detail.Manage") {
                    NavigationLink(value: EventDetailRoute.items(day)) {
                        Label("Register.Event.Detail.Items", systemImage: "bag")
                            .badge(event.items.count)
                    }
                    NavigationLink(value: EventDetailRoute.transactions(day)) {
                        Label("Register.Event.Detail.Transactions.List", systemImage: "doc.text")
                            .badge(day.transactions.count)
                    }
                    NavigationLink(value: EventDetailRoute.reservations(day)) {
                        Label("Register.Event.Detail.Reservations", systemImage: "person.2")
                            .badge(day.reservations.count)
                    }
                }
            }
        }
        .listSectionSpacing(.compact)
        .contentMargins(.top, 0, for: .scrollContent)
        .navigationTitle(event.name)
        .navigationSubtitle("\(event.venue) · \(event.booth)")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: EventDetailRoute.self) { route in
            switch route {
            case .register(let day):      RegisterView(event: event, day: day)
            case .items(let day):         ItemsSetupView(event: event, day: day)
            case .transactions(let day):  TransactionsView(event: event, day: day)
            case .reservations(let day):  ReservationsView(event: event, day: day)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Register.Common.Edit", systemImage: "pencil") { showEditEvent = true }
                    ExportMenu(event: event, currentDay: currentDay)
                    Section {
                        Button("Register.Event.Delete", systemImage: "trash", role: .destructive) {
                            showDeleteConfirm = true
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
            }
        }
        .sheet(isPresented: $showEditEvent) {
            EditEventSheet(event: event)
        }
        .confirmationDialog(
            "Register.Event.Delete.Confirm.Title",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Register.Event.Delete", role: .destructive) {
                context.delete(event)
                try? context.save()
                dismiss()
            }
            Button("Register.Common.Cancel", role: .cancel) { }
        } message: {
            Text("Register.Event.Delete.Confirm.Message")
        }
        .onAppear {
            if selectedDayID == nil {
                selectedDayID = event.sortedDays.first?.persistentModelID
            }
        }
    }

    private var currentDay: BoothEventDay? {
        event.sortedDays.first { $0.persistentModelID == selectedDayID } ?? event.sortedDays.first
    }
}

enum EventDetailRoute: Hashable {
    case register(BoothEventDay)
    case items(BoothEventDay)
    case transactions(BoothEventDay)
    case reservations(BoothEventDay)
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
