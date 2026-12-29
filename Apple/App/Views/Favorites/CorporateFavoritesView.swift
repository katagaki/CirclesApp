import SwiftUI

struct CorporateFavoritesView: View {

    let grid: FavoritesCorporateGrid?

    var body: some View {
        if let grid {
            ScrollView { grid }
        } else {
            ContentUnavailableView(
                "Favorites.NoFavorites",
                systemImage: "star.leadinghalf.filled",
                description: Text("Corporate.NoFavorites.Description")
            )
        }
    }
}
