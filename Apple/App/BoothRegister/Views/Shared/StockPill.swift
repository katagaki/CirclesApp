import SwiftUI

struct StockPill: View {
    var stock: Int

    var body: some View {
        CircleBlockPill(stock == 0 ? "Register.POS.Stock.SoldOut" : "Register.POS.Stock.Remaining \(stock)")
            .monospacedDigit()
    }
}
