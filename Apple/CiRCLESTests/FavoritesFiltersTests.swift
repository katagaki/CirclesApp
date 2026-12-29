import Foundation
import RADiUS
import Testing
@testable import CiRCLES

@MainActor
struct FavoritesFiltersTests {

    let items = [
        1111: CorporateFavoriteItem(eventNumber: 109, boothID: 1111, color: .red, memo: "", updateDate: .now),
        1124: CorporateFavoriteItem(eventNumber: 109, boothID: 1124, color: .green, memo: "", updateDate: .now)
    ]

    @Test func leavingCorporateHidesBoothsUntilExplicitlySelected() {
        let corporate = FavoritesFilters.corporateHallID
        #expect(FavoritesFilters.corporateItems(items, isCorporate: true, halls: [], colors: []) == items)
        #expect(FavoritesFilters.corporateItems(items, isCorporate: false, halls: [], colors: []).isEmpty)
        #expect(FavoritesFilters.corporateItems(items, isCorporate: false, halls: [1], colors: []).isEmpty)
        #expect(FavoritesFilters.corporateItems(items, isCorporate: false, halls: [corporate], colors: []) == items)
        #expect(FavoritesFilters.corporateItems(items, isCorporate: false, halls: [1, corporate], colors: []) == items)
    }

    @Test func colorsApplyToBoothsInBothCorporateAndMixedFavorites() {
        let red = Set([WebCatalogColor.red.rawValue])
        let corporate = FavoritesFilters.corporateItems(items, isCorporate: true, halls: [1], colors: red)
        let mixed = FavoritesFilters.corporateItems(
            items, isCorporate: false, halls: [1, FavoritesFilters.corporateHallID], colors: red
        )
        #expect(Set(corporate.keys) == [1111])
        #expect(mixed == corporate)
        #expect(FavoritesFilters.corporateItems(items, isCorporate: false, halls: [], colors: red).isEmpty)
    }
}
