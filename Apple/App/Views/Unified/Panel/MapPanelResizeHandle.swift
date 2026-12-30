import SwiftUI

struct MapPanelResizeHandle<Drag: Gesture>: View {
    let drag: Drag
    let adjust: (AccessibilityAdjustmentDirection) -> Void

    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 16, y: 36))
            path.addQuadCurve(to: CGPoint(x: 36, y: 16), control: CGPoint(x: 36, y: 36))
        }
        .stroke(Color.primary.opacity(0.46), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        .frame(width: 44, height: 44)
        .contentShape(.rect)
        .gesture(drag)
        .accessibilityElement()
        .accessibilityLabel("MapPanel.Resize")
        .accessibilityAdjustableAction(adjust)
    }
}
