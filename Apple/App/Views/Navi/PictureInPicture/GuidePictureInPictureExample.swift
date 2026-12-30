import SwiftUI

struct GuidePictureInPictureExample: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var home = false
    @State private var floating = false
    @State private var manual = false
    @State private var step = 2
    @State private var tap = 0

    private var stationary: Bool { reduceMotion || voiceOver || manual }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let origin = CGPoint(x: 10 + (width - 20) / 12, y: 38)
            ZStack {
                GuideExampleHome()
                GuideExampleApp()
                    .frame(width: width, height: proxy.size.height)
                    .clipShape(.rect(cornerRadius: 22))
                    .scaleEffect(home || stationary ? 0.09 : 1)
                    .opacity(home || stationary ? 0 : 1)
                    .position(home || stationary ? origin : CGPoint(x: width / 2, y: proxy.size.height / 2))
                GuideExampleWindow(step: step, tap: tap) { direction in
                    manual = true
                    tap = 0
                    step = min(3, max(1, step + direction))
                }
                .frame(width: 208)
                .scaleEffect(floating || stationary ? 1 : 0.14)
                .opacity(floating || stationary ? 1 : 0)
                .position(floating || stationary ? CGPoint(x: width - 116, y: 103) : origin)
                .allowsHitTesting(floating || stationary)
            }
        }
        .frame(maxWidth: 380)
        .frame(height: 258)
        .clipShape(.rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.primary.opacity(0.12)) }
        .task(id: stationary) {
            guard !stationary else { return }
            step = 2
            home = false
            floating = false
            tap = 0
            try? await demonstrate()
        }
    }

    private func demonstrate() async throws {
        while !Task.isCancelled {
            try await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeInOut(duration: 0.65)) { home = true }
            try await Task.sleep(for: .milliseconds(950))
            withAnimation(.spring(duration: 0.65, bounce: 0.16)) { floating = true }
            try await Task.sleep(for: .seconds(1))
            for direction in [-1, 1] {
                withAnimation(.easeOut(duration: 0.25)) { tap = direction }
                try await Task.sleep(for: .milliseconds(380))
                withAnimation(.easeInOut(duration: 0.3)) {
                    step = direction < 0 ? 1 : 2
                    tap = 0
                }
                try await Task.sleep(for: .seconds(1.25))
            }
            try await Task.sleep(for: .seconds(1))
            withAnimation(.easeInOut(duration: 0.55)) {
                floating = false
                home = false
            }
            try await Task.sleep(for: .milliseconds(550))
        }
    }
}
