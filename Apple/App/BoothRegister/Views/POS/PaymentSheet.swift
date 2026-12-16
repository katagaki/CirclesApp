import SwiftUI
import SwiftData

struct PaymentSheet: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @AppStorage("BoothRegister.ShowReceiptScreen") private var showReceiptScreen = true
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var cart: CartStore
    @Bindable var event: BoothEvent
    @Bindable var day: BoothEventDay
    var onConfirmed: () -> Void

    @State private var paid: Int = 0
    @State private var confirmedTx: SaleTransaction?
    @State private var showConfirmed = false

    var change: Int { max(0, paid - cart.subtotal) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Register.POS.Cart.Total") {
                        Text(currency.format(cart.subtotal))
                            .font(.title.weight(.bold))
                            .monospacedDigit()
                    }
                }

                Section("Register.Payment.Received") {
                    HStack {
                        Text(currency.symbol).foregroundStyle(.secondary)
                        TextField("0", value: currency.input($paid), format: .number.precision(.fractionLength(currency == .yen ? 0 : 2)))
                            .keyboardType(currency == .yen ? .numberPad : .decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.title.weight(.semibold))
                            .monospacedDigit()
                        Button {
                            paid = 0
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .opacity(paid == 0 ? 0 : 1)
                        .disabled(paid == 0)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(currency.quickAmounts, id: \.self) { amount in
                            Button {
                                paid += amount
                            } label: {
                                Text(currency.format(amount))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                            }
                            .buttonStyle(.bordered)
                            .tint(Brand.tint)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }

                Section {
                    LabeledContent("Register.Payment.Change") {
                        Text(currency.format(change))
                            .font(.largeTitle.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(Brand.tint)
                    }
                }
            }
            .navigationTitle("Register.Payment.Title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button {
                        confirm()
                    } label: {
                        Text("Register.Payment.Confirm").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(paid < cart.subtotal)
                }
            }
            .sheet(isPresented: $showConfirmed, onDismiss: {
                confirmedTx = nil
                paid = 0
                onConfirmed()
            }) {
                if let transaction = confirmedTx {
                    ConfirmedSheet(transaction: transaction, paid: paid) {
                        showConfirmed = false
                    }
                }
            }
        }
    }

    private func confirm() {
        guard !cart.isEmpty, paid >= cart.subtotal else { return }
        let transaction = SaleTransaction(
            number: (day.transactions.map(\.number).max() ?? 0) + 1,
            timestamp: Date(),
            total: cart.subtotal
        )
        transaction.day = day
        for line in cart.lines {
            let txLine = TransactionLine(itemName: line.name, qty: line.qty, unitPrice: line.price)
            transaction.lines.append(txLine)
            context.insert(txLine)
        }
        context.insert(transaction)
        for line in cart.lines {
            if let id = line.itemID,
               let item = event.items.first(where: { $0.persistentModelID == id }),
               let stock = item.stock(on: day) {
                stock.sold += line.qty
            }
        }
        try? context.save()
        cart.clear()
        if showReceiptScreen {
            confirmedTx = transaction
            showConfirmed = true
        } else {
            paid = 0
            onConfirmed()
        }
    }
}
