import SwiftUI

struct BoothRegisterOnboardingHero: View {

    struct Item {
        let tint: Color
        let price: Int
        let initialStock: Int
    }

    @State private var tappedCounts: [Int] = [0, 0, 0]

    private let items: [Item] = [
        Item(tint: .blue, price: 1000, initialStock: 12),
        Item(tint: .pink, price: 500, initialStock: 4),
        Item(tint: .teal, price: 1500, initialStock: 8)
    ]

    private var total: Int {
        zip(items, tappedCounts).reduce(0) { $0 + $1.0.price * $1.1 }
    }

    private var totalItems: Int {
        tappedCounts.reduce(0, +)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14.0) {
            HStack(alignment: .top, spacing: 12.0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    tile(item, tapped: tappedCounts[index])
                }
            }
            HStack(spacing: 10.0) {
                Text("Register.Onboarding.Hero.Count.\(totalItems)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(totalItems)))
                Spacer()
                Text("¥\(total.formatted())")
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(total)))
            }
            .padding(.horizontal, 14.0)
            .padding(.vertical, 10.0)
            .background(Color(.tertiarySystemGroupedBackground), in: .capsule)
        }
        .padding(18.0)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20.0))
        .accessibilityHidden(true)
        .task {
            await play()
        }
    }

    private func tile(_ item: Item, tapped: Int) -> some View {
        let remaining = max(0, item.initialStock - tapped)
        let stockColor: Color = remaining == 0 ? .red : (remaining <= 5 ? .orange : .primary)
        return VStack(alignment: .leading, spacing: 6.0) {
            RoundedRectangle(cornerRadius: 10.0, style: .continuous)
                .fill(item.tint.gradient)
                .aspectRatio(1.0, contentMode: .fit)
                .overlay(alignment: .topLeading) {
                    Text("\(remaining)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(stockColor)
                        .padding(.horizontal, 6.0)
                        .padding(.vertical, 2.0)
                        .background(.ultraThinMaterial, in: .capsule)
                        .contentTransition(.numericText(value: Double(remaining)))
                        .padding(6.0)
                }
                .overlay(alignment: .topTrailing) {
                    if tapped > 0 {
                        Text("×\(tapped)")
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6.0)
                            .padding(.vertical, 2.0)
                            .background(Color.accentColor, in: .capsule)
                            .padding(6.0)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .scaleEffect(tapped > 0 ? 0.97 : 1.0)
            Capsule()
                .fill(Color(.systemGray4))
                .frame(height: 8.0)
                .padding(.trailing, 12.0)
            Text("¥\(item.price.formatted())")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    private func play() async {
        guard totalItems == 0 else { return }
        try? await Task.sleep(for: .seconds(0.5))
        for index in [0, 1, 2, 1] {
            withAnimation(.bouncy) {
                tappedCounts[index] += 1
            }
            try? await Task.sleep(for: .seconds(0.55))
        }
    }
}
