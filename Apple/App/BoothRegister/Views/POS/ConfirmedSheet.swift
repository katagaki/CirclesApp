import SwiftUI
import SwiftData

struct ConfirmedSheet: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    var transaction: SaleTransaction
    var paid: Int
    var onDone: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 12) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 72))
                                .foregroundStyle(.green)
                            Text("Register.Payment.ThankYou")
                                .font(.title2.weight(.semibold))
                            Text(timeLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 12)
                }
                .listRowBackground(Color.clear)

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
                    LabeledContent("Register.Payment.Received") {
                        Text(currency.format(paid)).monospacedDigit()
                    }
                    LabeledContent("Register.Payment.Change") {
                        Text(currency.format(max(0, paid - transaction.total)))
                            .monospacedDigit()
                            .foregroundStyle(Brand.tint)
                            .fontWeight(.semibold)
                    }
                }
            }
            .navigationTitle("Register.Payment.ThankYou")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .bottomBar) {
                    Button {
                        onDone()
                    } label: {
                        Text("Register.Payment.Next").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
        }
    }

    private var timeLabel: String {
        let formatter = DateFormatter(); formatter.dateFormat = "HH:mm"
        return "#\(String(format: "%03d", transaction.number)) · \(formatter.string(from: transaction.timestamp))"
    }
}
