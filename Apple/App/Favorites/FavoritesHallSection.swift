import AXiS
import RADiUS

struct FavoritesHallSection: Identifiable {

    struct Entry: Identifiable {
        var circle: ComiketCircle
        var color: WebCatalogColor?

        var id: Int { circle.id }
    }

    static let unknownHallID: Int = -2

    var id: Int
    var name: String?
    var entries: [Entry]

    static func sections(
        groups: [String: [ComiketCircle]],
        maps: [ComiketMap],
        mapIDsByBlockID: [Int: Int],
        isGroupedByColor: Bool
    ) -> [FavoritesHallSection] {
        let entries: [Entry] = if isGroupedByColor {
            WebCatalogColor.allCases.flatMap { color in
                (groups[String(color.rawValue)] ?? []).map { Entry(circle: $0, color: color) }
            }
        } else {
            groups.values.flatMap { $0 }.sorted { $0.id < $1.id }.map { Entry(circle: $0) }
        }
        let mapIDs = Set(maps.map(\.id))
        let entriesByHall = Dictionary(grouping: entries) { entry in
            guard let mapID = mapIDsByBlockID[entry.circle.blockID], mapIDs.contains(mapID) else {
                return unknownHallID
            }
            return mapID
        }
        let halls = maps.map { (id: $0.id, name: Optional($0.name)) } + [(id: unknownHallID, name: nil)]
        return halls.compactMap { hall in
            entriesByHall[hall.id].map { FavoritesHallSection(id: hall.id, name: hall.name, entries: $0) }
        }
    }
}
