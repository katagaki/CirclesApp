import AXiS
import Foundation
import SQLite

extension DataFetcher {
    func circleLocation(
        for circle: CircleSummary, customEvent: CustomEvent?, entrances: CircleLocationEntrances
    ) async throws -> CircleLocation? {
        try Task.checkCancellation()
        guard let database else { throw CocoaError(.fileReadUnknown) }
        let event = Expression<Int>("comiketNo")
        let identifier = Expression<Int>("id")
        let placement = event == circle.eventNumber && Expression<Int>("blockId") == circle.blockID
            && Expression<Int>("spaceNo") == circle.spaceNumber
        let dates = Table("ComiketDateWC").filter(event == circle.eventNumber)
        let maps = Table("ComiketMapWC").filter(event == circle.eventNumber)
        let extended = Table("ComiketCircleExtend").filter(event == circle.eventNumber && identifier == circle.id)

        let customMap = customEvent?.map(for: circle)
        let mapID: Int
        if let customMap {
            mapID = customMap.id
        } else {
            let map = Expression<Int>("mapId")
            let layout = Table("ComiketLayoutWC").select(map).filter(placement)
            guard customEvent == nil, let row = try database.pluck(layout) else { return nil }
            mapID = try row.get(map)
        }
        guard let hall = try database.pluck(maps.filter(identifier == mapID)),
              let date = try database.pluck(dates.filter(identifier == circle.day)) else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let spaces = try locationSpaces(mapID: mapID, customMap: customMap, database: database)
        try Task.checkCancellation()
        let suffix = Expression<Int>("spaceNoSub")
        let url = Expression<String?>("url")
        let spacesOnDay = Table("ComiketCircleWC").select(identifier, suffix, url)
            .filter(placement && Expression<Int>("day") == circle.day)
        let rows = try Array(database.prepare(spacesOnDay))
        guard let selected = rows.first(where: { $0[identifier] == circle.id }),
              selected[suffix] == circle.spaceNumberSuffix,
              var layout = CircleLocationMap(
                spaces: spaces, circle: circle, suffixes: rows.map { $0[suffix] },
                isCustom: customMap != nil
              ) else { return nil }

        let name = try hall.get(Expression<String>("name"))
        let halls = customMap == nil ? hallAreas(inMap: mapID) : []
        let area = halls.first { !$0.name.isEmpty && $0.rect.contains(layout.center) }
        if customMap == nil, let code = ComiketHall(rawValue: try hall.get(Expression<String>("filename"))) {
            layout.entrance = try await entrances.nearest(to: layout, in: area, hall: code, day: circle.day)
        }

        let twitter = try database.pluck(extended)?.get(Expression<String?>("twitterURL"))
        let profile = try selected.get(url)
        let handle = twitter.flatMap(CircleLocation.xHandle)
            ?? profile.flatMap { $0.contains("/") ? CircleLocation.xHandle($0) : nil }
        return CircleLocation(
            circle: circle, date: ComiketDate(from: date).date, hall: area?.name ?? name, handle: handle, map: layout
        )
    }

    private func locationSpaces(
        mapID: Int, customMap: CustomMap?, database: Connection
    ) throws -> [CircleLocationMap.Space] {
        if let customMap {
            return customMap.spaces.map { space in
                let layout = LayoutCatalogMapping(
                    blockID: space.blockID, spaceNumber: space.spaceNumber, positionX: space.x,
                    positionY: space.y, layoutType: space.layoutType
                )
                return CircleLocationMap.Space(
                    layout: layout, block: space.blockName, size: space.rect(defaultSize: customMap.spaceSize).size
                )
            }
        }
        let id = Expression<Int>("id")
        let name = Expression<String>("name")
        let blocks = try database.prepare(Table("ComiketBlockWC").select(id, name)).reduce(into: [Int: String]()) {
            $0[$1[id]] = $1[name]
        }
        let layouts = layoutMappings(inMap: mapID, useHighResolutionMaps: true)
        guard !layouts.isEmpty else { throw CocoaError(.fileReadUnknown) }
        return layouts.compactMap { layout in
            guard let block = blocks[layout.blockID] else { return nil }
            return CircleLocationMap.Space(layout: layout, block: block, size: CGSize(width: 40, height: 40))
        }
    }
}

private extension CustomEvent {
    nonisolated func map(for circle: CircleSummary) -> CustomMap? {
        guard eventNumber == circle.eventNumber,
              let selected = circles.first(where: { $0.id == circle.id }),
              selected.dayID == circle.day, selected.blockID == circle.blockID,
              selected.spaceNumber == circle.spaceNumber,
              selected.spaceNumberSuffix == circle.spaceNumberSuffix else { return nil }
        return maps.first { $0.id == selected.mapID && $0.dayID == circle.day }
    }
}
