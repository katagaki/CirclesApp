import SwiftUI

struct BoothRegisterOnboardingHero: View {

    private struct MenuItem {
        let price: Int
        let tint: Color
    }

    @State private var tappedCounts: [Int] = [0, 0, 0, 0]
    @State private var activeTapIndex: Int?

    private let items: [MenuItem] = [
        MenuItem(price: 1000, tint: .indigo),
        MenuItem(price: 500, tint: .orange),
        MenuItem(price: 800, tint: .pink),
        MenuItem(price: 300, tint: .teal)
    ]

    private var total: Int {
        zip(items, tappedCounts).reduce(0) { $0 + $1.0.price * $1.1 }
    }

    private var totalItems: Int {
        tappedCounts.reduce(0, +)
    }

    var body: some View {
        VStack(spacing: 12.0) {
            oshinagakiSheet
            cartBar
        }
        .accessibilityHidden(true)
        .task {
            await play()
        }
    }

    private var oshinagakiSheet: some View {
        HStack(alignment: .top, spacing: 8.0) {
            hotspot(index: 0) {
                bookArtwork(tint: items[0].tint)
            }
            .frame(maxWidth: .infinity)

            VStack(spacing: 8.0) {
                hotspot(index: 1) {
                    artPrintArtwork(tint: items[1].tint)
                }
                .frame(height: 70.0)

                HStack(spacing: 8.0) {
                    hotspot(index: 2, compact: true) {
                        badgeArtwork(tint: items[2].tint)
                    }
                    hotspot(index: 3, compact: true) {
                        charmArtwork(tint: items[3].tint)
                    }
                }
                .frame(height: 70.0)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(height: 148.0)
        .padding(12.0)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20.0))
        .overlay {
            RoundedRectangle(cornerRadius: 20.0, style: .continuous)
                .strokeBorder(Color(.separator).opacity(0.35), lineWidth: 1.0)
        }
    }

    private func hotspot<Artwork: View>(
        index: Int,
        compact: Bool = false,
        @ViewBuilder artwork: () -> Artwork
    ) -> some View {
        let item = items[index]
        let count = tappedCounts[index]
        let isPressed = activeTapIndex == index

        return ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 12.0, style: .continuous)
                .fill(item.tint.opacity(0.12))

            artwork()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text("¥\(item.price.formatted())")
                .font((compact ? Font.caption2 : Font.caption).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, compact ? 5.0 : 6.0)
                .padding(.vertical, 2.0)
                .background(.black.opacity(0.55), in: .capsule)
                .padding(compact ? 5.0 : 6.0)

            RoundedRectangle(cornerRadius: 12.0, style: .continuous)
                .fill(Brand.tint.opacity(isPressed ? 0.24 : 0.0))

            RoundedRectangle(cornerRadius: 12.0, style: .continuous)
                .strokeBorder(
                    isPressed ? Brand.tint : (count > 0 ? Brand.tint.opacity(0.65) : Color.primary.opacity(0.18)),
                    style: StrokeStyle(
                        lineWidth: isPressed ? 2.0 : 1.25,
                        dash: count > 0 || isPressed ? [] : [4, 3]
                    )
                )
        }
        .clipShape(.rect(cornerRadius: 12.0))
        .overlay(alignment: .topTrailing) {
            if count > 0 {
                Text("×\(count)")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, compact ? 5.0 : 6.0)
                    .padding(.vertical, 2.0)
                    .background(Brand.tint, in: .capsule)
                    .padding(compact ? 4.0 : 6.0)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .overlay {
            if isPressed {
                Circle()
                    .strokeBorder(Brand.tint.opacity(0.8), lineWidth: 2.0)
                    .frame(width: 28.0, height: 28.0)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .scaleEffect(isPressed ? 0.96 : 1.0)
    }

    private func bookArtwork(tint: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6.0, style: .continuous)
                .fill(tint.gradient)
                .frame(width: 68.0, height: 92.0)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(.black.opacity(0.18))
                        .frame(width: 6.0)
                }
                .overlay(alignment: .top) {
                    VStack(spacing: 5.0) {
                        Capsule()
                            .fill(.white.opacity(0.85))
                            .frame(width: 34.0, height: 5.0)
                        Capsule()
                            .fill(.white.opacity(0.45))
                            .frame(width: 24.0, height: 3.5)
                    }
                    .padding(.top, 14.0)
                    .padding(.leading, 4.0)
                }
                .overlay(alignment: .bottomTrailing) {
                    Circle()
                        .fill(.white.opacity(0.22))
                        .frame(width: 28.0, height: 28.0)
                        .offset(x: 6.0, y: 6.0)
                }
                .clipShape(.rect(cornerRadius: 6.0))
                .shadow(color: tint.opacity(0.3), radius: 6.0, y: 3.0)
        }
        .padding(.bottom, 16.0)
    }

    private func artPrintArtwork(tint: Color) -> some View {
        HStack(spacing: 8.0) {
            RoundedRectangle(cornerRadius: 5.0, style: .continuous)
                .fill(tint.gradient)
                .frame(width: 44.0, height: 34.0)
                .overlay(alignment: .bottomLeading) {
                    Circle()
                        .fill(.white.opacity(0.35))
                        .frame(width: 14.0, height: 14.0)
                        .padding(5.0)
                }
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .fill(.white.opacity(0.75))
                        .frame(width: 7.0, height: 7.0)
                        .padding(6.0)
                }
                .shadow(color: tint.opacity(0.25), radius: 4.0, y: 2.0)

            VStack(alignment: .leading, spacing: 5.0) {
                Capsule()
                    .fill(tint.opacity(0.5))
                    .frame(width: 44.0, height: 5.0)
                Capsule()
                    .fill(tint.opacity(0.28))
                    .frame(width: 30.0, height: 4.0)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12.0)
        .padding(.bottom, 16.0)
    }

    private func badgeArtwork(tint: Color) -> some View {
        Circle()
            .fill(tint.gradient)
            .frame(width: 28.0, height: 28.0)
            .overlay {
                Circle()
                    .strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
                    .padding(3.0)
            }
            .shadow(color: tint.opacity(0.28), radius: 3.0, y: 2.0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .padding(.bottom, 16.0)
            .padding(.trailing, 8.0)
    }

    private func charmArtwork(tint: Color) -> some View {
        RoundedRectangle(cornerRadius: 6.0, style: .continuous)
            .fill(tint.gradient)
            .frame(width: 24.0, height: 28.0)
            .overlay(alignment: .top) {
                Circle()
                    .fill(Color(.secondarySystemGroupedBackground))
                    .frame(width: 4.5, height: 4.5)
                    .padding(.top, 3.5)
            }
            .shadow(color: tint.opacity(0.28), radius: 3.0, y: 2.0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .padding(.bottom, 16.0)
    }

    private var cartBar: some View {
        HStack(spacing: 8.0) {
            HStack(spacing: 10.0) {
                Image(systemName: "cart")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("¥\(total.formatted())")
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(total)))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14.0)
            .frame(height: 46.0)
            .background(Color(.secondarySystemGroupedBackground), in: .capsule)
            .overlay {
                Capsule()
                    .strokeBorder(Color(.separator).opacity(0.35), lineWidth: 1.0)
            }

            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 46.0, height: 46.0)
                .background(Brand.tint.opacity(totalItems > 0 ? 1.0 : 0.45), in: .circle)
        }
    }

    private func play() async {
        guard totalItems == 0 else { return }
        try? await Task.sleep(for: .seconds(0.45))
        for index in [0, 1, 2, 0] {
            withAnimation(.easeOut(duration: 0.16)) {
                activeTapIndex = index
                tappedCounts[index] += 1
            }
            try? await Task.sleep(for: .seconds(0.18))
            withAnimation(.easeInOut(duration: 0.2)) {
                activeTapIndex = nil
            }
            try? await Task.sleep(for: .seconds(0.45))
        }
    }
}
