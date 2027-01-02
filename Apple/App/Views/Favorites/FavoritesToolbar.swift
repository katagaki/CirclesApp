import SwiftUI

struct FavoritesToolbar: ToolbarContent {
    @Environment(UserSelections.self) private var selections

    @Binding var displayMode: CircleDisplayMode
    @Binding var listDisplayMode: ListDisplayMode
    @Binding var gridColumns: Int

    var body: some ToolbarContent {

        ToolbarSpacer(.fixed, placement: .bottomBar)
        ToolbarItemGroup(placement: .bottomBar) {
            FavoritesColorFilterButton()
            if !selections.isCorporate {
                FavoritesHallFilterButton()
            }
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        if !selections.isCorporate {
            ToolbarItem(placement: .bottomBar) {
                FavoritesActionButton()
            }
            ToolbarSpacer(.fixed, placement: .bottomBar)
        }
        ToolbarItem(placement: .bottomBar) {
            DisplaySettingsMenu(
                displayMode: $displayMode,
                listDisplayMode: $listDisplayMode,
                gridColumns: $gridColumns
            )
        }
    }
}
