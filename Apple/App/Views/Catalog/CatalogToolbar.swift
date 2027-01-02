import SwiftUI

struct CatalogToolbar: ToolbarContent {
    @Environment(UserSelections.self) private var selections

    var body: some ToolbarContent {
        if !selections.isCorporate {
            ToolbarItemGroup(placement: .bottomBar) {
                CatalogGenreMenu()
                CatalogBlockMenu()
            }
            ToolbarSpacer(.fixed, placement: .bottomBar)
        }
        DefaultToolbarItem(kind: .search, placement: .bottomBar)
    }
}
