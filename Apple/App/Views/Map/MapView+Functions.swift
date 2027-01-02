import SwiftUI
import AXiS

extension MapView {
    func updateCanvasSize(_ image: UIImage) {
        mapper.canvasSize = CGSize(
            width: image.size.width,
            height: image.size.height
        )
    }

    func reloadAll(requestID: String) {
        if mapImage != nil || genreImage != nil || !mapper.layouts.isEmpty {
            withAnimation(.smooth.speed(2.0)) {
                mapper.removeAllLayouts()
                mapImage = nil
                genreImage = nil
            }
        }
        // Kick off the image and layout loads immediately rather than waiting for the
        // clear animation to finish, so the map and its overlays appear as soon as possible.
        Task { await reloadMapImage() }
        loadLayouts(requestID: requestID)
    }

    func loadLayouts(requestID: String) {
        if let map = selections.map {
            let mapID = map.id
            let selectedDate = selections.date?.id
            let useHighResolutionMaps = useHighResolutionMaps
            let revision = authenticator.isUsingWithoutAccount ? customEvents.loadedRevision : nil
            Task.detached {
                await reloadMapLayouts(
                    requestID: requestID,
                    mapID: mapID,
                    selectedDate: selectedDate,
                    useHighResolutionMaps: useHighResolutionMaps,
                    customRevision: revision
                )
            }
        }
    }

    func reloadMapImage() async {
        guard let requestID = mapInvalidationID,
              let date = selections.date,
              let map = selections.map else {
            mapImage = nil
            genreImage = nil
            return
        }
        let hadPreviousImage = mapImage != nil
        let newMapImage: UIImage?
        if authenticator.isUsingWithoutAccount {
            newMapImage = await database.mapImageAsync(named: map.filename)
        } else if let selectedHall = ComiketHall(rawValue: map.filename) {
            newMapImage = await database.mapImageAsync(
                for: selectedHall,
                on: date.id,
                usingHighDefinition: useHighResolutionMaps
            )
        } else {
            newMapImage = nil
        }
        guard requestID == mapInvalidationID else { return }
        if hadPreviousImage {
            withAnimation(.smooth.speed(2.0)) {
                mapImage = newMapImage
            }
        } else {
            mapImage = newMapImage
        }
        if !authenticator.isUsingWithoutAccount {
            await reloadGenreImage()
        }
    }

    func reloadGenreImage() async {
        guard let requestID = mapInvalidationID,
              !authenticator.isUsingWithoutAccount, showGenreOverlay,
              let date = selections.date,
              let map = selections.map,
              let selectedHall = ComiketHall(rawValue: map.filename) else {
            genreImage = nil
            return
        }
        let newGenreImage = await database.genreImageAsync(
            for: selectedHall,
            on: date.id,
            usingHighDefinition: useHighResolutionMaps
        )
        guard requestID == mapInvalidationID, !authenticator.isUsingWithoutAccount, showGenreOverlay else { return }
        withAnimation(.smooth.speed(2.0)) {
            genreImage = newGenreImage
        }
    }

    func reloadMapLayouts(
        requestID: String,
        mapID: Int,
        selectedDate: Int?,
        useHighResolutionMaps: Bool,
        customRevision: Int?
    ) async {
        var layoutWebCatalogIDMappings: [LayoutCatalogMapping: [Int]] = [:]
        if let selectedDate {
            let actor = DataFetcher(database: database.newReadOnlyTextConnection())
            let layoutCatalogMappings = await actor.layoutMappings(
                inMap: mapID,
                useHighResolutionMaps: useHighResolutionMaps
            )
            if customRevision != nil {
                for mapping in layoutCatalogMappings {
                    layoutWebCatalogIDMappings[mapping] = []
                }
            }
            if layoutCatalogMappings.count > 0 {
                let populated = await actor.layoutCatalogMappingToWebCatalogIDs(
                    forMappings: layoutCatalogMappings, on: selectedDate
                )
                for (mapping, ids) in populated {
                    layoutWebCatalogIDMappings[mapping] = ids
                }
            }
        }

        await MainActor.run {
            guard requestID == mapInvalidationID else { return }
            if let customRevision, customRevision != customEvents.loadedRevision { return }
            if authenticator.isUsingWithoutAccount,
               let customMap = customEvents.customMap(id: mapID) {
                mapper.customSpaceSize = CGSize(
                    width: CGFloat(customMap.spaceSize),
                    height: CGFloat(customMap.spaceSize)
                )
                var perSpaceSizes: [String: CGSize] = [:]
                for space in customMap.spaces {
                    if let w = space.width, let h = space.height, w > 0, h > 0 {
                        perSpaceSizes[space.id] = CGSize(width: CGFloat(w), height: CGFloat(h))
                    }
                }
                mapper.customSpaceSizes = perSpaceSizes
            } else {
                mapper.customSpaceSize = nil
                mapper.customSpaceSizes = [:]
            }
            withAnimation(.smooth.speed(2.0)) {
                mapper.layouts = layoutWebCatalogIDMappings
            }
        }
    }

    func resumeGuide() async {
        guard let map = selections.map, let date = selections.date else { return }
        let hall = ComiketHall(rawValue: map.filename)
        if !authenticator.isUsingWithoutAccount && hall == nil { return }
        await navigator.resume(
            eventNumber: planner.activeEventNumber,
            mapID: map.id,
            mapName: map.name,
            hall: hall,
            mapFilename: authenticator.isUsingWithoutAccount ? map.filename : nil,
            customSpaceSize: authenticator.isUsingWithoutAccount ? CGFloat(spaceSize) : nil,
            day: date.id,
            layouts: mapper.layouts,
            database: database
        )
    }
}
