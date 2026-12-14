import SwiftUI
import SwiftData

struct TransactionsView: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @Bindable var event: BoothEvent
    @Bindable var day: BoothEventDay
    var body: some View {
        Group {
            if day.transactions.isEmpty {
                ContentUnavailableView(
                    "Register.Transactions.Title",
                    systemImage: "doc.text",
                    description: Text("Register.Transactions.Empty")
                )
            } else {
                List {
                    Section {
                        LabeledContent("Register.Event.Detail.Revenue") {
                            Text(currency.format(totalRevenue))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(Brand.tint)
                        }
                        LabeledContent("Register.Event.Detail.Transactions") {
                            Text("\(day.transactions.count)").monospacedDigit()
                        }
                        LabeledContent("Register.Transactions.Items.Sold") {
                            Text("\(totalItems)").monospacedDigit()
                        }
                    } header: {
                        Text("Register.Event.Detail.Today")
                    }

                    Section("Register.Transactions.Title") {
                        ForEach(sortedTransactions, id: \.persistentModelID) { transaction in
                            NavigationLink(value: transaction.persistentModelID) {
                                TransactionRow(transaction: transaction)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Register.Transactions.Title")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: PersistentIdentifier.self) { id in
            if let tx = day.transactions.first(where: { $0.persistentModelID == id }) {
                TransactionDetailView(transaction: tx)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    TxBreakdownView(event: event, day: day)
                } label: {
                    Label("Register.Transactions.Breakdown.Title", systemImage: "chart.bar")
                }
            }
        }
    }

    private var totalRevenue: Int { day.transactions.reduce(0) { $0 + $1.total } }
    private var totalItems: Int { day.transactions.reduce(0) { $0 + $1.itemCount } }

    private var sortedTransactions: [SaleTransaction] {
        day.transactions.sorted { $0.timestamp > $1.timestamp }
    }
}

private struct TransactionDetailView: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    var transaction: SaleTransaction

    var body: some View {
        Form {
            Section("Register.Transactions.Title") {
                ForEach(transaction.lines, id: \.id) { line in
                    LabeledContent {
                        Text(currency.format(line.subtotal)).monospacedDigit()
                    } label: {
                        Text("\(line.itemName) × \(line.qty)")
                    }
                }
            }
            Section {
                LabeledContent("Register.POS.Cart.Total") {
                    Text(currency.format(transaction.total)).monospacedDigit()
                }
            }
        }
        .navigationTitle(titleLabel)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var titleLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return "#\(String(format: "%03d", transaction.number)) · \(formatter.string(from: transaction.timestamp))"
    }
}
