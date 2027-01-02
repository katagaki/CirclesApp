import SwiftUI

struct BuysScopePicker: View {
    @Environment(Unifier.self) private var unifier
    @Binding var scope: BuysScope

    private let tabs: [GlassViewPicker<BuysScope>.Tab] = [
        .init(id: .mine, title: "Buys.Scope.Mine"),
        .init(id: .shared, title: "Buys.Scope.Shared")
    ]

    var body: some View {
        if unifier.usesWidePanel {
            GlassViewPicker(tabs: tabs, selected: scope) { scope = $0 }
                .glassEffect(.regular, in: .capsule)
        } else {
            Picker("ViewTitle.Buys", selection: $scope) {
                ForEach(tabs) { tab in
                    Text(tab.title).tag(tab.id)
                }
            }
            .pickerStyle(.segmented)
        }
    }
}
