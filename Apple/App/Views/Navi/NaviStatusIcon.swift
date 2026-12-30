import SwiftUI

struct NaviStatusIcon: View {

    @Environment(Navigator.self) var navigator

    var size: CGFloat = 48.0

    var body: some View {
        if navigator.isFinished {
            badge("flag.checkered", color: .green)
        } else if navigator.isTrapped {
            badge("exclamationmark.triangle.fill", color: .orange)
        } else if let step = navigator.currentStep {
            badge(step.symbolName, color: .accentColor)
        } else {
            ProgressView()
        }
    }

    func badge(_ systemName: String, color: Color) -> some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: .rect(cornerRadius: size * 0.29))
            .contentTransition(.symbolEffect(.replace))
    }
}
