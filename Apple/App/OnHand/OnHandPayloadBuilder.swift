import CoreGraphics
import Foundation
import AXiS
import RADiUS

@MainActor
enum OnHandPayloadBuilder {

    static func build(
        favoriteItems: [UserFavorites.Response.FavoriteItem],
        wcIDMappedItems: [Int: UserFavorites.Response.FavoriteItem],
        database: Database,
        events: Events,
        customEvent: CustomEvent? = nil,
        navigator: Navigator,
        visitedCircleIDs: Set<Int>
    ) async -> OnHandPayload? {
        let eventNumber = customEvent?.eventNumber ?? events.activeEventNumber
        guard eventNumber > 0 else { return nil }

        let guide = await buildGuide(
            navigator: navigator,
            database: database,
            customEvent: customEvent,
            eventNumber: eventNumber
        )

        var payloadFavorites: [OnHandFavorite] = []

        if !favoriteItems.isEmpty {
            let fetcher = DataFetcher(database: database.getTextDatabase())
            let circleIdentifiers = await fetcher.circles(forFavorites: favoriteItems)
            if !circleIdentifiers.isEmpty {
                let circles = database.circles(circleIdentifiers)
                let maps = database.maps()
                let colorsByWebCatalogID = wcIDMappedItems

                var mapNamesByBlockID: [Int: String] = [:]
                var mapFilenamesByBlockID: [Int: String] = [:]
                for blockID in Set(circles.map { $0.blockID }) {
                    guard !Task.isCancelled else { return nil }
                    if let mapID = await fetcher.mapID(forBlock: blockID),
                       let map = maps.first(where: { $0.id == mapID }) {
                        mapNamesByBlockID[blockID] = map.name
                        mapFilenamesByBlockID[blockID] = map.filename
                    }
                }

                let hallFilenamesByCircleID = circles.reduce(into: [Int: String]()) { result, circle in
                    result[circle.id] = mapFilenamesByBlockID[circle.blockID]
                }
                let placements = await OnHandMapGeometry.placements(
                    for: circles,
                    hallFilenames: hallFilenamesByCircleID,
                    customEvent: customEvent,
                    database: database
                )

                var itemsByCircleID: [Int: [OnHandBuyItem]] = [:]
                for entry in BuysDatabase.shared.entries(for: eventNumber) {
                    itemsByCircleID[entry.circleID] = entry.items.map { item in
                        OnHandBuyItem(
                            id: item.id,
                            name: item.name,
                            cost: item.cost,
                            statusValue: item.status.rawValue
                        )
                    }
                }

                payloadFavorites = circles.compactMap { circle in
                    guard let spaceLabel = circle.spaceName() else { return nil }
                    let webCatalogID = circle.extendedInformation?.webCatalogID ?? 0
                    let color = colorsByWebCatalogID[webCatalogID]?.favorite.color ?? .uncolored
                    let filename = mapFilenamesByBlockID[circle.blockID] ?? ""
                    return OnHandFavorite(
                        id: circle.id,
                        webCatalogID: webCatalogID,
                        circleName: circle.circleName,
                        spaceLabel: spaceLabel,
                        hallName: mapNamesByBlockID[circle.blockID] ?? "",
                        hallFilename: filename,
                        mapKey: OnHandMapGeometry.mapKey(day: circle.day, hallFilename: filename),
                        mapRect: placements[circle.id],
                        day: circle.day,
                        colorValue: color.rawValue,
                        isVisited: visitedCircleIDs.contains(circle.id),
                        items: itemsByCircleID[circle.id] ?? []
                    )
                }
            }
        }

        if payloadFavorites.isEmpty && guide == nil && customEvent == nil {
            return nil
        }

        let calendar = calendarInEventTimeZone()
        let days: [OnHandDay]
        if let customEvent {
            days = customEvent.days.sorted(by: { $0.id < $1.id }).map { day in
                let components = calendar.dateComponents([.month, .day], from: day.date)
                return OnHandDay(
                    id: day.id,
                    month: components.month ?? 0,
                    day: components.day ?? 0,
                    label: day.label.isEmpty ? nil : day.label
                )
            }
        } else {
            days = database.dates().map { date in
                let components = calendar.dateComponents([.month, .day], from: date.date)
                return OnHandDay(
                    id: date.id,
                    month: components.month ?? 0,
                    day: components.day ?? 0
                )
            }
        }

        let eventName = customEvent?.name
            ?? database.events().first(where: { $0.eventNumber == eventNumber })?.name
            ?? ""

        return OnHandPayload(
            eventNumber: eventNumber,
            eventName: eventName,
            generatedAt: .now,
            days: days,
            favorites: payloadFavorites.sorted { $0.spaceLabel < $1.spaceLabel },
            guide: guide
        )
    }

    static func buildGuide(
        navigator: Navigator,
        database: Database,
        customEvent: CustomEvent? = nil,
        eventNumber: Int
    ) async -> OnHandGuide? {
        guard navigator.isActive else { return nil }

        let hallName = navigator.activeMapName ?? ""
        let isCorporate = navigator.activeIsCorporate
        let mapKey: String
        if isCorporate, let area = navigator.activeCorporateArea {
            mapKey = OnHandMapGeometry.corporateMapKey(area: area)
        } else if let day = navigator.activeDay, let filename = navigator.activeMapFilename {
            mapKey = OnHandMapGeometry.mapKey(day: day, hallFilename: filename)
        } else {
            mapKey = ""
        }

        let route = navigator.route
        let guidance = navigator.currentGuidance
        let step = guidance?.step
        let stop = guidance?.stop
        let isVisited = navigator.currentStopIsVisited

        let circleID = stop?.circleID ?? 0
        let buysEntryID = isCorporate ? BuysDatabase.corporateEntryID(for: circleID) : circleID
        let guideEventNumber = navigator.activeEventNumber ?? eventNumber
        let items: [OnHandBuyItem]
        if let entry = BuysDatabase.shared.entry(for: buysEntryID, eventNumber: guideEventNumber) {
            items = entry.items.map { item in
                OnHandBuyItem(
                    id: item.id,
                    name: item.name,
                    cost: item.cost,
                    statusValue: item.status.rawValue
                )
            }
        } else {
            items = []
        }

        let mapSize = await guideMapSize(navigator: navigator, customEvent: customEvent, database: database)
        var stepPath: [OnHandPoint] = []
        var legPath: [OnHandPoint] = []
        var currentPoint: OnHandPoint?
        var stopRect: OnHandRect?
        if let mapSize, mapSize.width > 0.0, mapSize.height > 0.0 {
            if let path = step?.path {
                stepPath = path.map { point in
                    OnHandPoint(
                        x: Double(point.x / mapSize.width),
                        y: Double(point.y / mapSize.height)
                    )
                }
            }
            if let route, let stopIndex = step?.stopIndex, route.legs.indices.contains(stopIndex) {
                legPath = route.legs[stopIndex].map { point in
                    OnHandPoint(
                        x: Double(point.x / mapSize.width),
                        y: Double(point.y / mapSize.height)
                    )
                }
            }
            if let location = navigator.currentLocation {
                currentPoint = OnHandPoint(
                    x: Double(location.x / mapSize.width),
                    y: Double(location.y / mapSize.height)
                )
            }
            if let stop {
                if isCorporate {
                    let matching = navigator.activeCorporateLayouts.filter { $0.boothID == stop.circleID }
                    if let union = matching.dropFirst().reduce(matching.first?.rect, { acc, layout in
                        acc?.union(layout.rect)
                    }) {
                        stopRect = OnHandRect(
                            originX: Double(union.origin.x / mapSize.width),
                            originY: Double(union.origin.y / mapSize.height),
                            width: Double(union.width / mapSize.width),
                            height: Double(union.height / mapSize.height)
                        )
                    }
                }
                if stopRect == nil {
                    let side = navigator.activePlanningSpaceSize
                    let originX = stop.spaceCenter.x - side / 2.0
                    let originY = stop.spaceCenter.y - side / 2.0
                    stopRect = OnHandRect(
                        originX: Double(originX / mapSize.width),
                        originY: Double(originY / mapSize.height),
                        width: Double(side / mapSize.width),
                        height: Double(side / mapSize.height)
                    )
                }
            }
        }

        return OnHandGuide(
            hallName: hallName,
            mapKey: mapKey,
            instruction: guidance?.instruction ?? "",
            symbolName: guidance?.symbolName ?? "point.bottomleft.forward.to.point.topright.scurvepath",
            stopSpace: stop?.spaceName ?? "",
            stopName: stop?.name ?? "",
            circleID: circleID,
            buysEntryID: buysEntryID,
            isCorporate: isCorporate,
            colorValue: stop?.colorRawValue ?? 0,
            stepIndex: navigator.stepIndex,
            stepCount: route?.steps.count ?? 0,
            stopNumber: step.map { $0.stopIndex + 1 } ?? 0,
            stopCount: route?.stops.count ?? 0,
            isArriving: step?.isArrival ?? false,
            isVisited: isVisited,
            canReportBlocked: navigator.canReportBlocked,
            isPlanning: navigator.isPlanning,
            isTrapped: navigator.isTrapped,
            isFinished: navigator.isFinished,
            canCircleBack: navigator.canCircleBack,
            canGoBack: navigator.canGoBack,
            stopRect: stopRect,
            stepPath: stepPath,
            legPath: legPath,
            currentPoint: currentPoint,
            items: items
        )
    }

    private static func guideMapSize(
        navigator: Navigator,
        customEvent: CustomEvent?,
        database: Database
    ) async -> CGSize? {
        if navigator.activeIsCorporate, let area = navigator.activeCorporateArea {
            if let size = await database.corporateMapImageAsync(forArea: area)?.size {
                return size
            }
        } else if let hall = navigator.activeHall, let day = navigator.activeDay {
            if let size = await database.mapImageAsync(for: hall, on: day, usingHighDefinition: true)?.size {
                return size
            }
        } else if let filename = navigator.activeMapFilename {
            if let customMap = customEvent?.maps.first(where: { $0.filename == filename }),
               customMap.imageWidth > 0, customMap.imageHeight > 0 {
                return CGSize(width: customMap.imageWidth, height: customMap.imageHeight)
            }
            if let size = await database.mapImageAsync(named: filename)?.size {
                return size
            }
        }
        return navigator.activeMapSize
    }

    private static func calendarInEventTimeZone() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        if let timeZone = TimeZone(identifier: "Asia/Tokyo") {
            calendar.timeZone = timeZone
        }
        return calendar
    }
}
