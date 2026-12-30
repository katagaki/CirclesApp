import SwiftUI

struct BuysScopePicker: View {
    @Binding var scope: BuysScope

    var body: some View {
        Picker("ViewTitle.Buys", selection: $scope) {
            Text("Buys.Scope.Mine").tag(BuysScope.mine)
            Text("Buys.Scope.Shared").tag(BuysScope.shared)
        }
        .pickerStyle(.segmented)
    }
}
