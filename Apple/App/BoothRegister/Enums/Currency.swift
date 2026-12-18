import SwiftUI

enum Currency: String, CaseIterable, Identifiable {
    case yen = "JPY"
    case dollar = "USD"

    var id: String { rawValue }

    var labelKey: LocalizedStringKey {
        switch self {
        case .yen:    "Register.Currency.Yen"
        case .dollar: "Register.Currency.Dollar"
        }
    }

    private static let usdPerJpy: Double = 1.0 / 150.0

    // Quick "received amount" denominations, expressed in the underlying yen.
    // USD values are derived from the conversion rate so they render as
    // $1 / $5 / $10 / $50 / $100.
    var quickAmounts: [Int] {
        switch self {
        case .yen:
            return [100, 500, 1000, 5000, 10000]
        case .dollar:
            return [1, 5, 10, 50, 100].map { Int((Double($0) / Self.usdPerJpy).rounded()) }
        }
    }

    var symbol: String { self == .yen ? "¥" : "$" }

    private static let yenFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.positivePrefix = "¥"
        formatter.negativePrefix = "-¥"
        return formatter
    }()

    private static let dollarFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter
    }()

    func format(_ amount: Int) -> String {
        let formatter = self == .yen ? Self.yenFormatter : Self.dollarFormatter
        let value = self == .yen ? NSNumber(value: amount) : NSNumber(value: Double(amount) * Self.usdPerJpy)
        return formatter.string(from: value) ?? value.stringValue
    }

    func input(_ yen: Binding<Int>) -> Binding<Double> {
        let rate = self == .yen ? 1.0 : Self.usdPerJpy
        return Binding(
            get: { Double(yen.wrappedValue) * rate },
            set: { value in
                guard let amount = Int(exactly: (value / rate).rounded()) else { return }
                yen.wrappedValue = max(0, amount)
            }
        )
    }
}
