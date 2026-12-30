import SwiftUI

struct GuidePictureInPictureExample: View {

    @State private var step = 2

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: ["arrow.turn.up.left", "arrow.up", "arrow.turn.up.right"][step - 1])
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.tint, in: .rect(cornerRadius: 10))
                Text("Navi.PictureInPicture.Step.\(step)")
                    .font(.headline)
                    .contentTransition(.numericText())
                Spacer()
                Text(verbatim: "\(step) / 3")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            RouteOnboardingHero()
                .overlay {
                    HStack(spacing: 24) {
                        Button("Route.Previous", systemImage: "gobackward.10") { step = max(1, step - 1) }
                            .disabled(step == 1)
                        Image(systemName: "pause.fill")
                            .accessibilityHidden(true)
                        Button("Route.Next", systemImage: "goforward.10") { step = min(3, step + 1) }
                            .disabled(step == 3)
                    }
                    .labelStyle(.iconOnly)
                    .font(.title2.bold())
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .environment(\.colorScheme, .dark)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.black.opacity(0.32))
                }
        }
        .frame(maxWidth: 280)
        .background(.background)
        .clipShape(.rect(cornerRadius: 24))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
    }
}
