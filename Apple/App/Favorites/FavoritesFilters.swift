import Combine
import Foundation
import SwiftUI
import AXiS

let filteredColorsKey = "Favorites.FilteredColors"
let filteredHallsKey = "Favorites.FilteredHalls"
let groupByHallKey = "Favorites.GroupByHall"
let collapsedHallsKey = "Favorites.CollapsedHalls"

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
    @Published var isGroupedByHall: Bool = false {
        didSet {
            UserDefaults.standard.set(isGroupedByHall, forKey: groupByHallKey)
        }
    }
    @Published var collapsedHalls: Set<Int> = [] {
        didSet {
            UserDefaults.standard.set(Array(collapsedHalls), forKey: collapsedHallsKey)
        }
    }
    @Published var hasUncoloredFavorites: Bool = false

    var mapIDsByBlockID: [Int: Int] = [:]

    init() {
        let defaults = UserDefaults.standard
        self.colors = Set(defaults.array(forKey: filteredColorsKey) as? [Int] ?? [])
        self.halls = Set(defaults.array(forKey: filteredHallsKey) as? [Int] ?? [])
        self.isGroupedByHall = defaults.bool(forKey: groupByHallKey)
        self.collapsedHalls = Set(defaults.array(forKey: collapsedHallsKey) as? [Int] ?? [])
    }

    func toggleCollapsedHall(_ hallID: Int) {
        collapsedHalls.formSymmetricDifference([hallID])
    }

    func filtered(_ groups: [String: [ComiketCircle]]) -> [String: [ComiketCircle]] {
        if colors.isEmpty && halls.isEmpty {
            return groups
        }

        var results: [String: [ComiketCircle]] = [:]
        for (colorKey, circles) in groups {
            if !colors.isEmpty && !colors.contains(Int(colorKey) ?? -1) {
                continue
            }
            if halls.isEmpty {
                results[colorKey] = circles
            } else {
                results[colorKey] = circles.filter({
                    if let mapID = mapIDsByBlockID[$0.blockID] {
                        return halls.contains(mapID)
                    }
                    return false
                })
            }
        }
        return results
    }

    func hallSections(
        of filteredGroups: [String: [ComiketCircle]],
        maps: [ComiketMap],
        isGroupedByColor: Bool
    ) -> [FavoritesHallSection]? {
        guard isGroupedByHall, !maps.isEmpty else { return nil }
        return FavoritesHallSection.sections(
            groups: filteredGroups,
            maps: maps,
            mapIDsByBlockID: mapIDsByBlockID,
            isGroupedByColor: isGroupedByColor
        )
    }
}

struct FavoritesFiltersKey: @preconcurrency EnvironmentKey {
    @MainActor static let defaultValue = FavoritesFilters()
}

extension EnvironmentValues {
    var favoritesFilters: FavoritesFilters {
        get { self[FavoritesFiltersKey.self] }
        set { self[FavoritesFiltersKey.self] = newValue }
    }
}
