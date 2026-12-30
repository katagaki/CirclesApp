import SwiftUI

struct CircleToolsCoverModifier: ViewModifier {

    @Environment(CircleTools.self) var circleTools
    @Environment(Unifier.self) var unifier

    let isPanelHost: Bool

    var isHosting: Bool {
        isPanelHost == unifier.presentsMyComiketFromPanel
    }

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: Binding(
                get: { isHosting ? circleTools.activeTool : nil },
                set: { if $0 == nil { circleTools.activeTool = nil } }
            )) { tool in
                switch tool {
                case .register: BoothRegisterView()
                case .cuts: CircleCutsView()
                case .location: CircleLocationMaker()
                }
            }
    }
}

extension View {
    func circleToolsCover(isPanelHost: Bool) -> some View {
        modifier(CircleToolsCoverModifier(isPanelHost: isPanelHost))
    }
}
