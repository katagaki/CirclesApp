import ORBiT
import SwiftUI

struct UnifiedViewPicker: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(Events.self) var planner
    @Environment(Unifier.self) var unifier
    @Environment(SharedBuysSession.self) var sharedBuys
    @Environment(UserSelections.self) var selections

    private typealias Tab = GlassViewPicker<UnifiedPath>.Tab

    private var tabs: [Tab] {
        var options: [Tab] = []
        func add(_ path: UnifiedPath, _ title: LocalizedStringKey, _ symbol: String) {
            options.append(Tab(id: path, title: title, symbol: unifier.tabStyle == .labels ? nil : symbol))
        }
        if !authenticator.isUsingWithoutAccount {
            add(
                .circles,
                selections.isCorporate ? "ViewTitle.Corporate" : "ViewTitle.Circles",
                selections.isCorporate ? "building.2.fill" : "square.grid.2x2.fill"
            )
        }
        if isFavoritesAvailable { add(.favorites, "ViewTitle.Favorites", "star.fill") }
        if sharedBuys.isFeatureEnabled { add(.buys, "ViewTitle.Buys", "bag.fill") }
        add(.navi, "ViewTitle.Navi", "location.north.fill")
        return options
    }

    private var picker: some View {
        @Bindable var unifier = unifier
        return Picker(selection: $unifier.current) {
            ForEach(tabs) { tab in
                if let symbol = tab.symbol {
                    Label(tab.title, systemImage: symbol).tag(tab.id)
                } else {
                    Text(tab.title).tag(tab.id)
                }
            }
        } label: {
            EmptyView()
        }
        .id("Unifier.Picker")
    }

    var body: some View {
        Group {
            if unifier.tabStyle == .menu,
               let selected = tabs.first(where: { $0.id == unifier.current }) ?? tabs.first,
               let symbol = selected.symbol {
                Menu {
                    picker.pickerStyle(.inline)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: symbol)
                        Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                    }
                    .frame(width: 64, height: 44)
                    .contentShape(.capsule)
                }
                .accessibilityLabel(Text(selected.title))
            } else if unifier.usesWidePanel {
                GlassViewPicker(tabs: tabs, selected: unifier.current) { path in
                    unifier.current = path
                    if unifier.isLandscapeBar { unifier.expand() }
                }
            } else {
                picker.pickerStyle(.segmented)
            }
        }
        .onChange(of: isFavoritesAvailable, initial: true) {
            if !isFavoritesAvailable && unifier.current == .favorites {
                unifier.current = .circles
            }
        }
        .onChange(of: authenticator.isUsingWithoutAccount, initial: true) { _, isAccountless in
            if isAccountless && (unifier.current == .circles || unifier.current == nil) {
                unifier.current = .favorites
            }
        }
    }

    var isFavoritesAvailable: Bool {
        authenticator.isUsingWithoutAccount || planner.isActiveEventLatest || selections.isCorporate
    }
}
