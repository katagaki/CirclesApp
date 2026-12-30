import SwiftUI

struct GuideExampleWindow: View {

    let screenWidth: CGFloat
    let compact: Bool
    let step: Int
    let tap: Int
    let move: (Int) -> Void

    var body: some View {
        ZStack(alignment: .top) {
            Color(uiColor: .systemBackground)
                .overlay {
                    RouteOnboardingHero(progress: 1)
                        .frame(width: 580, height: 580 * RouteOnboardingHero.height / RouteOnboardingHero.width)
                        .scaleEffect(compact ? 0.61 : max(0.74, screenWidth / 580))
                        .offset(x: CGFloat(2 - step) * 42, y: compact ? 25 : -28)
                }
            VStack(spacing: 0) {
                HStack {
                    Image(systemName: ["arrow.turn.up.left", "arrow.up", "arrow.turn.up.right"][step - 1])
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(.tint, in: .rect(cornerRadius: 9))
                    Text("Navi.PictureInPicture.Step.\(step)")
                        .font(.system(size: 15, weight: .semibold))
                        .contentTransition(.numericText())
                    Spacer()
                    Text(verbatim: "\(step) / 3")
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .background(.regularMaterial)
                HStack(spacing: 20) {
                    control(-1)
                    Image(systemName: "pause.fill")
                        .accessibilityHidden(true)
                    control(1)
                }
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black.opacity(0.32))
            }
            .opacity(compact ? 1 : 0)
            .allowsHitTesting(compact)
            .accessibilityHidden(!compact)
        }
        .overlay(alignment: .bottom) {
            GuideExamplePanel()
                .offset(y: compact ? 80 : 0)
                .opacity(compact ? 0 : 1)
                .allowsHitTesting(false)
        }
        .clipShape(.rect(cornerRadius: compact ? 20 : 0))
        .shadow(color: .black.opacity(0.28), radius: 8, y: 4)
    }

    private func control(_ direction: Int) -> some View {
        Button {
            move(direction)
        } label: {
            Image(systemName: direction < 0 ? "gobackward.10" : "goforward.10")
                .frame(width: 46, height: 46)
                .background(.black.opacity(0.46), in: .circle)
                .overlay {
                    Circle().stroke(.white, lineWidth: 3)
                        .scaleEffect(tap == direction ? 1.22 : 0.8)
                        .opacity(tap == direction ? 1 : 0)
                }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "hand.point.up.left.fill")
                        .foregroundStyle(.white)
                        .shadow(radius: 2)
                        .offset(x: 6, y: 10)
                        .opacity(tap == direction ? 1 : 0)
                }
        }
        .buttonStyle(.plain)
        .scaleEffect(tap == direction ? 0.9 : 1)
        .disabled(!(1...3).contains(step + direction))
        .accessibilityLabel(direction < 0 ? Text("Route.Previous") : Text("Route.Next"))
    }
}
