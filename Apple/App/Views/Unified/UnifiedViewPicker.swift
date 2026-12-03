import ORBiT
import SwiftUI

struct UnifiedViewPicker: View {

    @Environment(Events.self) var planner
    @Environment(Unifier.self) var unifier
    @Environment(SharedBuysSession.self) var sharedBuys
    @Environment(UserSelections.self) var selections

    var body: some View {
        @Bindable var unifier = unifier
        Picker(selection: $unifier.current) {
            Text(selections.isCorporate ? "ViewTitle.Corporate" : "ViewTitle.Circles")
                .tag(UnifiedPath.circles)
            if isFavoritesAvailable {
                Text("ViewTitle.Favorites")
                    .tag(UnifiedPath.favorites)
            }
            if sharedBuys.isFeatureEnabled {
                Text("ViewTitle.Buys")
                    .tag(UnifiedPath.buys)
            }
            Text("ViewTitle.Navi")
                .tag(UnifiedPath.navi)
        } label: {
            // Label intentionally left empty; the picker uses segmented style.
        }
            .id("Unifier.Picker")
            .pickerStyle(.segmented)
            .onChange(of: isFavoritesAvailable, initial: true) {
                if !isFavoritesAvailable && unifier.current == .favorites {
                    unifier.current = .circles
                }
            }
    }

    var isFavoritesAvailable: Bool {
        planner.isActiveEventLatest || selections.isCorporate
    }
}
