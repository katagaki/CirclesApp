import SwiftUI

struct ElementRotationSection: View {
    @Binding var rotation: CGFloat

    var body: some View {
        Section("Cuts.TextEditor.Rotation") {
            HStack {
                Text("Cuts.TextEditor.Angle")
                Spacer()
                Text("\(Int(rotation))°")
                    .foregroundStyle(.secondary)
            }
            Slider(value: $rotation, in: -180...180, step: 1)
        }
    }
}
