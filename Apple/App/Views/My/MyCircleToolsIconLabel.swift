import SwiftUI

struct MyCircleToolsIconLabel: View {

    let title: LocalizedStringKey
    let image: String
    let color: Color

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(image)
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: 15.0, weight: .regular))
                .foregroundStyle(.white)
                .frame(width: 30.0, height: 30.0)
                .background(color.gradient, in: .rect(cornerRadius: 8.0, style: .continuous))
        }
    }
}
