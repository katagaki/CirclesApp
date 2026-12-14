import SwiftUI

struct StockPill: View {
    var stock: Int

    var body: some View {
        Text(stock == 0 ? "Register.POS.Stock.SoldOut" : "Register.POS.Stock.Remaining \(stock)")
            .font(.caption)
            .fontWeight(.semibold)
            .monospacedDigit()
            .foregroundStyle(color)
            .padding(.vertical, 2.0)
            .padding(.horizontal, 6.0)
            .background(Material.thin)
            .clipShape(.capsule)
            .overlay {
                Capsule()
                    .stroke(color.opacity(0.5), lineWidth: 1 / 3)
            }
    }

    private var color: Color {
        if stock == 0 {
            .red
        } else if stock <= 10 {
            .orange
        } else {
            Color(uiColor: .label)
        }
    }
}
