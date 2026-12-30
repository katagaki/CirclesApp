import SwiftUI

/// Search starts a new route, so it is taken away while one is running.
struct NaviSearchModifier: ViewModifier {

    @Environment(Navigator.self) var navigator
    @Environment(Unifier.self) var unifier
    @Environment(UserSelections.self) var selections

    @Binding var text: String
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        if navigator.isActive || unifier.displayMode == .panel {
            content
        } else {
            content
                .searchable(
                    text: $text,
                    isPresented: $isPresented,
                    placement: .toolbar,
                    prompt: selections.isCorporate ? "Corporate.Search.Prompt" : "Circles.Search.Prompt"
                )
        }
    }
}
