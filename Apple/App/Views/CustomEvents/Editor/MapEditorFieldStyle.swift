import SwiftUI

struct MapEditorFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12.0)
            .padding(.vertical, 10.0)
            .background(.fill.tertiary, in: .rect(cornerRadius: 12.0))
    }
}
