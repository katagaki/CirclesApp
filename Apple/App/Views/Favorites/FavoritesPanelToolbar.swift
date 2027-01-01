import SwiftUI

struct FavoritesPanelToolbar: View {
    @Environment(\.favoritesFilters) private var filters
    @Environment(UserSelections.self) private var selections
    @Environment(Unifier.self) private var unifier

    @Binding var displayMode: CircleDisplayMode
    @Binding var listDisplayMode: ListDisplayMode
    @Binding var gridColumns: Int

    private var actionsWidth: CGFloat? {
        guard unifier.usesWidePanel else { return nil }
        if unifier.isLandscapeSheet { return 219 }
        return unifier.showsPanelFilterTitles ? 338 : 260
    }

    var body: some View {
        PanelToolbar {
            if unifier.usesWidePanel {
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                HStack(spacing: 0) {
                    FavoritesColorFilterButton()
                        .labelStyle(PanelFilterLabelStyle(count: filters.colors.count))
                    if !selections.isCorporate {
                        Divider().frame(height: 20)
                        FavoritesHallFilterButton()
                            .labelStyle(PanelFilterLabelStyle(count: filters.halls.count))
                    }
                }
                .padding(.horizontal, 4)
                .frame(height: 44)
                .glassEffect(.regular, in: .capsule)
                if !selections.isCorporate {
                    FavoritesActionButton()
                }
                DisplaySettingsMenu(
                    displayMode: $displayMode,
                    listDisplayMode: $listDisplayMode,
                    gridColumns: $gridColumns
                )
            }
            .frame(width: actionsWidth)
        }
    }
}
