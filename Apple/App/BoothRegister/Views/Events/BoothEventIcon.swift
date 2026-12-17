import SwiftUI

struct BoothEventIcon: View {
    let color: Color
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: "calendar")
            .font(.system(size: size / 2, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: .circle)
            .accessibilityHidden(true)
    }
}
