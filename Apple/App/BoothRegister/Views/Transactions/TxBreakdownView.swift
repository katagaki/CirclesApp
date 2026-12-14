import SwiftUI
import SwiftData

struct TxBreakdownView: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @Bindable var event: BoothEvent
    @Bindable var day: BoothEventDay

    var body: some View {
        Group {
            if items.isEmpty {
                ContentUnavailableView(
                    "Register.Transactions.Breakdown.Title",
                    systemImage: "chart.bar",
                    description: Text("Register.Transactions.Empty")
                )
            } else {
                List {
                    Section {
                        LabeledContent("Register.Event.Detail.Revenue") {
                            Text(currency.format(day.revenue))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(Brand.tint)
                        }
                        LabeledContent("Register.Transactions.Items.Sold") {
                            Text("\(day.soldCount)").monospacedDigit()
                        }
                        LabeledContent("Register.Event.Detail.Stock.Remaining") {
                            Text("\(day.stockLeft)").monospacedDigit()
                        }
                    }
                    Section("Register.Transactions.Breakdown.Title") {
                        ForEach(items, id: \.id) { item in
                            BreakdownRow(item: item, day: day)
                        }
                    }
                }
            }
        }
        .navigationTitle("Register.Transactions.Breakdown.Title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var items: [InventoryItem] {
        event.items
            .filter { ($0.stock(on: day)?.sold ?? 0) > 0 }
            .sorted { ($0.stock(on: day)?.sold ?? 0) > ($1.stock(on: day)?.sold ?? 0) }
    }
}
