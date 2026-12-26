import SwiftUI

struct PixelFieldRow: View {
    let title: LocalizedStringKey
    @Binding var value: CGFloat

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField(title, value: $value, format: FloatingPointFormatStyle<CGFloat>())
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 80)
            Text("Cuts.Common.Px")
        }
    }
}
