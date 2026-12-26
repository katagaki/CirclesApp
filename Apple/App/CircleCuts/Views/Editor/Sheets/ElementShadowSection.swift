import SwiftUI

struct ElementShadowSection: View {
    @Binding var shadow: TextShadowStyle

    var body: some View {
        Section("Cuts.TextEditor.Shadow") {
            Toggle("Cuts.TextEditor.Shadow", isOn: $shadow.enabled.animation(.smooth.speed(2.0)))
            if shadow.enabled {
                ColorPickerRow(title: String(localized: "Cuts.TextEditor.ShadowColor"), color: $shadow.color)
                HStack {
                    Text("Cuts.TextEditor.Radius")
                    Spacer()
                    Stepper("\(shadow.radius, specifier: "%.1f")",
                            value: $shadow.radius, in: 0...20, step: 0.5)
                }
                HStack {
                    Text("Cuts.TextEditor.OffsetX")
                    Spacer()
                    Stepper("\(shadow.offsetX, specifier: "%.1f")",
                            value: $shadow.offsetX, in: -20...20, step: 0.5)
                }
                HStack {
                    Text("Cuts.TextEditor.OffsetY")
                    Spacer()
                    Stepper("\(shadow.offsetY, specifier: "%.1f")",
                            value: $shadow.offsetY, in: -20...20, step: 0.5)
                }
            }
        }
    }
}
