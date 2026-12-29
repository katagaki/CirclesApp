import Combine
import Foundation

let filteredColorsKey = "Favorites.FilteredColors"
let filteredHallsKey = "Favorites.FilteredHalls"

@MainActor
final class FavoritesFilters: ObservableObject {

    static let corporateHallID: Int = -1

    @Published var colors: Set<Int> = [] {
        didSet {
            UserDefaults.standard.set(Array(colors), forKey: filteredColorsKey)
        }
    }
    @Published var halls: Set<Int> = [] {
        didSet {
            UserDefaults.standard.set(Array(halls), forKey: filteredHallsKey)
        }
    }
    @Published var hasUncoloredFavorites: Bool = false

    var mapIDsByBlockID: [Int: Int] = [:]

    init() {
        let defaults = UserDefaults.standard
        self.colors = Set(defaults.array(forKey: filteredColorsKey) as? [Int] ?? [])
        self.halls = Set(defaults.array(forKey: filteredHallsKey) as? [Int] ?? [])
    }

    static func corporateItems(
        _ items: [Int: CorporateFavoriteItem],
        isCorporate: Bool,
        halls: Set<Int>,
        colors: Set<Int>
    ) -> [Int: CorporateFavoriteItem] {
        guard isCorporate || halls.contains(corporateHallID) else { return [:] }
        guard !colors.isEmpty else { return items }
        return items.filter { colors.contains($0.value.color.rawValue) }
    }
}
