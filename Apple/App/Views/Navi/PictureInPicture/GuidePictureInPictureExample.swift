import SwiftUI

struct GuidePictureInPictureExample: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var floating = false
    @State private var manual = false
    @State private var step = 2
    @State private var tap: GuideExampleWindow.Tap?
    @State private var showsControls = true

    private var stationary: Bool { reduceMotion || voiceOver || manual }

    var body: some View {
        GeometryReader { proxy in
            let compact = floating || stationary
            let size = proxy.size
            ZStack(alignment: .topTrailing) {
                GuideExampleHome()
                GuideExampleWindow(
                    screenWidth: size.width, compact: compact, step: step,
                    tap: tap, showsControls: showsControls
                ) { target in
                    manual = true
                    tap = nil
                    switch target {
                    case .step(let direction):
                        step = min(3, max(1, step + direction))
                    case .window:
                        withAnimation(.easeInOut(duration: 0.25)) { showsControls.toggle() }
                    }
                }
                .frame(width: compact ? 236 : size.width, height: compact ? 201 : size.height)
                .padding(compact ? 16 : 0)
            }
        }
        .frame(height: 302)
        .clipped()
        .task(id: stationary) {
            guard !manual else { return }
            tap = nil
            showsControls = true
            guard !stationary else { return }
            step = 2
            floating = false
            try? await demonstrate()
        }
    }

    private func demonstrate() async throws {
        while !Task.isCancelled {
            try await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeInOut(duration: 0.9)) { floating = true }
            try await Task.sleep(for: .seconds(1.6))
            for direction in [-1, 1] {
                withAnimation(.easeOut(duration: 0.25)) { tap = .step(direction) }
                try await Task.sleep(for: .milliseconds(380))
                withAnimation(.easeInOut(duration: 0.3)) {
                    step = direction < 0 ? 1 : 2
                    tap = nil
                }
                try await Task.sleep(for: .seconds(1.25))
            }
            withAnimation(.easeOut(duration: 0.25)) { tap = .window }
            try await Task.sleep(for: .milliseconds(380))
            withAnimation(.easeInOut(duration: 0.3)) {
                tap = nil
                showsControls = false
            }
            try await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeInOut(duration: 0.55)) {
                floating = false
            }
            try await Task.sleep(for: .milliseconds(550))
            showsControls = true
        }
    }
}
