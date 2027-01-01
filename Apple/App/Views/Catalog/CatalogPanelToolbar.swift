import SwiftUI

struct CatalogPanelToolbar: View {
    @Environment(UserSelections.self) private var selections
    @Environment(Unifier.self) private var unifier

    @Binding var searchTerm: String
    @Binding var isSearchActive: Bool
    @Binding var displayMode: CircleDisplayMode
    @Binding var listDisplayMode: ListDisplayMode
    @Binding var gridColumns: Int

    private var showsFilters: Bool {
        !unifier.isLandscapeSheet || (!unifier.isMinimized && !isSearchActive && searchTerm.isEmpty)
    }

    var body: some View {
        let singleRow = unifier.usesWidePanel || selections.isCorporate
        let layout = singleRow ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 8))
        PanelToolbar {
            layout {
                PanelSearch(text: $searchTerm, isPresented: $isSearchActive)
                if showsFilters {
                    HStack(spacing: 8) {
                        if !selections.isCorporate {
                            filters
                        }
                        DisplaySettingsMenu(
                            displayMode: $displayMode,
                            listDisplayMode: $listDisplayMode,
                            gridColumns: $gridColumns
                        )
                    }
                }
            }
        }
    }

    private var filters: some View {
        let showTitles = unifier.showsPanelFilterTitles
        return HStack(spacing: 0) {
            CatalogGenreMenu()
                .labelStyle(PanelFilterLabelStyle(count: selections.genres.count))
            Divider().frame(height: 20)
            CatalogBlockMenu()
                .labelStyle(PanelFilterLabelStyle(count: selections.blocks.count))
        }
        .padding(.horizontal, showTitles ? 6 : 0)
        .frame(width: unifier.usesWidePanel ? (showTitles ? 218 : 94) : nil, height: 44)
        .glassEffect(.regular, in: .capsule)
    }
}
