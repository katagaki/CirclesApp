import SwiftUI
import AXiS

struct CorporateFavoritesView: View {

    @Environment(Favorites.self) var favorites
    @EnvironmentObject var filters: FavoritesFilters

    let booths: [CorporateBooth]
    let columns: Int
    let onSelect: (CorporateBooth) -> Void
    let onDoubleTap: ((CorporateBooth) -> Void)?

    var filteredBooths: [CorporateBooth] {
        let colors = filters.colors
        guard !colors.isEmpty else { return booths }
        return booths.filter { booth in
            guard let color = favorites.corporateItems[booth.id]?.color else { return false }
            return colors.contains(color.rawValue)
        }
    }

    var body: some View {
        ScrollView {
            FavoritesCorporateGrid(
                booths: filteredBooths,
                columns: columns,
                onSelect: onSelect,
                onDoubleTap: onDoubleTap
            )
        }
        .overlay {
            if filteredBooths.isEmpty {
                ContentUnavailableView(
                    "Favorites.NoFavorites",
                    systemImage: "star.leadinghalf.filled",
                    description: Text("Corporate.NoFavorites.Description")
                )
            }
        }
    }
}
