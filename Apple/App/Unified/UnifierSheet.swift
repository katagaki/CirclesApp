import SwiftUI

struct UnifierPanelModifier: ViewModifier {
    @Environment(Unifier.self) var unifier

    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        @Bindable var unifier = unifier
        content.sheet(isPresented: $unifier.isPresenting) {
            UnifiedPanel()
                .presentationCompactAdaptation(unifier.isLandscapeSheet ? .none : .automatic)
                .navigationTransition(.zoom(sourceID: "BottomPanel", in: namespace))
        }
    }
}

extension View {
    func unifierPanel(namespace: Namespace.ID) -> some View {
        self.modifier(UnifierPanelModifier(namespace: namespace))
    }
}
