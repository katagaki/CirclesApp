import AXiS
import RADiUS
import SQLite
import Testing
@testable import CiRCLES

struct FavoritesHallSectionTests {

    let circles: [Int: ComiketCircle]
    let maps: [ComiketMap]
    let mapIDsByBlockID = [10: 1, 20: 2, 30: 99]

    init() throws {
        let connection = try Connection(.inMemory)
        try connection.execute("""
            CREATE TABLE ComiketCircleWC (
                comiketNo INTEGER, id INTEGER, pageNo INTEGER, cutIndex INTEGER, day INTEGER, blockId INTEGER,
                spaceNo INTEGER, spaceNoSub INTEGER, genreId INTEGER, circleName TEXT, circleKana TEXT,
                penName TEXT, bookName TEXT, url TEXT, mailAddr TEXT, description TEXT, memo TEXT,
                updateId INTEGER, updateData TEXT, circlems TEXT, rss TEXT, updateFlag INTEGER
            );
            CREATE TABLE ComiketCircleExtend (comiketNo INTEGER, id INTEGER);
            CREATE TABLE ComiketMapWC (
                comiketNo INTEGER, id INTEGER, name TEXT, filename TEXT, x INTEGER, y INTEGER, w INTEGER, h INTEGER,
                allFilename TEXT, x2 INTEGER, y2 INTEGER, w2 INTEGER, h2 INTEGER, rotate INTEGER
            );
            """)
        for (id, blockID) in [(1, 20), (2, 10), (3, 10), (4, 30), (5, 40)] {
            try connection.run("""
                INSERT INTO ComiketCircleWC VALUES
                (109, \(id), 1, 1, 1, \(blockID), 1, 0, 1, '', '', '', '', '', '', '', '', 1, '', '', '', 0)
                """)
        }
        for (id, name) in [(1, "東123"), (2, "東7"), (3, "西12")] {
            try connection.run("""
                INSERT INTO ComiketMapWC VALUES (109, \(id), '\(name)', '', 0, 0, 1, 1, '', 0, 0, 1, 1, 0)
                """)
        }
        let id = Expression<Int>("id")
        let circlesTable = Table("ComiketCircleWC")
        let extendedTable = Table("ComiketCircleExtend")
        let joinedTable = circlesTable.join(.leftOuter, extendedTable, on: circlesTable[id] == extendedTable[id])
        let loaded = try connection.prepare(joinedTable).map { ComiketCircle(from: $0) }
        circles = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
        maps = try connection.prepare(Table("ComiketMapWC")).map { ComiketMap(from: $0) }
    }

    func sections(_ groups: [WebCatalogColor: [Int]], isGroupedByColor: Bool) -> [FavoritesHallSection] {
        FavoritesHallSection.sections(
            groups: Dictionary(uniqueKeysWithValues: groups.map { color, ids in
                (String(color.rawValue), ids.compactMap { circles[$0] })
            }),
            maps: maps,
            mapIDsByBlockID: mapIDsByBlockID,
            isGroupedByColor: isGroupedByColor
        )
    }

    @Test func followsMapOrderAndSkipsEmptyHalls() {
        let sections = sections([.uncolored: [1, 2, 3]], isGroupedByColor: false)
        #expect(sections.map(\.name) == ["東123", "東7"])
        #expect(sections.map { $0.entries.map(\.id) } == [[2, 3], [1]])
    }

    @Test func ordersByColorWithinAHallOnlyWhenGroupedByColor() {
        let colors = WebCatalogColor.allCases
        let groups = [colors[1]: [3], colors[2]: [2]]
        let byColor = sections(groups, isGroupedByColor: true)
        #expect(byColor.first?.entries.map(\.id) == [3, 2])
        #expect(byColor.first?.entries.map(\.color) == [colors[1], colors[2]])
        let plain = sections(groups, isGroupedByColor: false)
        #expect(plain.first?.entries.map(\.id) == [2, 3])
        #expect(plain.first?.entries.allSatisfy { $0.color == nil } == true)
    }

    @Test func putsCirclesWithoutAKnownHallLast() {
        let sections = sections([.uncolored: [1, 4, 5]], isGroupedByColor: false)
        #expect(sections.map(\.id) == [2, FavoritesHallSection.unknownHallID])
        #expect(sections.last?.name == nil)
        #expect(sections.last?.entries.map(\.id) == [4, 5])
    }
}
