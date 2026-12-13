import SwiftUI
import TipKit
import AXiS

struct MapView: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Database.self) var database
    @Environment(Events.self) var planner
    @Environment(Favorites.self) var favorites
    @Environment(UserSelections.self) var selections
    @Environment(Mapper.self) var mapper
    @Environment(Unifier.self) var unifier
    @Environment(Navigator.self) var navigator

    @State var mapImage: UIImage?
    @State var genreImage: UIImage?

    @State var isInitialLoadCompleted: Bool = false

    @AppStorage(wrappedValue: 1.0, "Map.ZoomScale") var zoomScale: Double
    @AppStorage(wrappedValue: 3, "Map.ZoomDivisor") var zoomDivisor: Int
    @AppStorage(wrappedValue: false, "Map.ShowsGenreOverlays") var showGenreOverlay: Bool
    @AppStorage(wrappedValue: true, "Customization.UseHighResolutionMaps") var useHighResolutionMaps: Bool
    @AppStorage(wrappedValue: .popover, "Map.ScrollType") var scrollType: MapAutoScrollType

    var spaceSize: Int {
        if authenticator.isUsingWithoutAccount {
            return customEvents.spaceSize(forMapID: selections.map?.id)
        }
        return useHighResolutionMaps ? 40 : 20
    }

    var mapInvalidationID: String {
        let customTag = authenticator.isUsingWithoutAccount ? "_E\(planner.activeEventNumber)" : ""
        return "M\(selections.fullMapID)_R\(useHighResolutionMaps ? "H" : "L")\(customTag)"
    }

    var popoverInvalidationID: String {
        "R\(useHighResolutionMaps ? 1 : 0)"
    }

    var body: some View {
        VStack(alignment: .leading) {
            if selections.isCorporate {
                CorporateMapView()
            } else if let mapImage {
                MapScrollView(zoomScale: Binding(
                    get: { CGFloat(zoomScale) },
                    set: { zoomScale = Double($0) }
                ), onTap: {
                    unifier.closeOfflineStatus()
                }, onLongPress: { location in
                    guard navigator.isActive || favorites.isAvailable else { return }
                    navigator.hold(location, spaceSize: CGFloat(spaceSize))
                }, content: {
                    ZStack(alignment: .topLeading) {
                        MapLayer(image: mapImage)
                        MapFavoritesLayer(spaceSize: spaceSize)
                        MapVisitedLayer(spaceSize: spaceSize)
                        MapFilterLayer(spaceSize: spaceSize)
                        if showGenreOverlay, let genreImage {
                            MapLayer(image: genreImage)
                        }
                        MapLayoutLayer(spaceSize: spaceSize)
                        MapRouteLayer(spaceSize: spaceSize)
                        MapHighlightLayer()
                        MapPopoverLayer { selection in
                            MapPopoverDetail(selection: selection)
                        }
                        MapRouteHoldLayer(spaceSize: spaceSize)
                    }
                })
                .onChange(of: mapper.popoverPosition) { _, newValue in
                    if scrollType == .popover {
                        mapper.scrollToPosition = newValue
                    }
                }
            } else if authenticator.isUsingWithoutAccount && !customEvents.hasAnyMaps {
                ContentUnavailableView {
                    Label("CustomEvents.NoMaps", systemImage: "map")
                } description: {
                    Text("CustomEvents.NoMaps.Description")
                } actions: {
                    VStack(spacing: 10.0) {
                        Button("CustomEvents.Import.File", systemImage: "doc.fill") {
                            unifier.isMapFileImporterPresenting = true
                        }
                        .buttonStyle(.borderedProminent)
                        Button("CustomEvents.Import.Photos", systemImage: "photo.on.rectangle") {
                            unifier.isMapPhotoPickerPresenting = true
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } else if !unifier.isDataReady || database.maps().isEmpty {
                ProgressView()
            } else {
                ContentUnavailableView(
                    "Map.NoMapSelected",
                    systemImage: "doc.questionmark",
                    description: Text("Map.NoMapSelected.Description")
                )
            }
        }
        .onAppear {
            if !isInitialLoadCompleted {
                isInitialLoadCompleted = true
                if let map = selections.map {
                    reloadAll()
                    navigator.loadHalls(inMap: map.id, hall: ComiketHall(rawValue: map.filename),
                                       day: selections.date?.id, database: database)
                }
            }
        }
        .onChange(of: mapImage) { _, newImage in
            if let newImage, !selections.isCorporate {
                updateCanvasSize(newImage)
            }
        }
        .onChange(of: mapInvalidationID) {
            mapper.popoverData = nil
            if navigator.isActive {
                navigator.end()
            }
            navigator.clearClosures()
            if let map = selections.map {
                navigator.loadHalls(inMap: map.id, hall: ComiketHall(rawValue: map.filename),
                                       day: selections.date?.id, database: database)
            }
            reloadAll()
        }
        .onChange(of: popoverInvalidationID) {
            mapper.popoverData = nil
            if let mapImage {
                updateCanvasSize(mapImage)
            }
        }
        .onChange(of: customEvents.loadedRevision) { _, _ in
            if authenticator.isUsingWithoutAccount, mapImage != nil, let map = selections.map {
                let mapID = map.id
                let selectedDate = selections.date?.id
                let isCustom = true
                let useHD = useHighResolutionMaps
                Task.detached {
                    await reloadMapLayouts(
                        mapID: mapID,
                        selectedDate: selectedDate,
                        useHighResolutionMaps: useHD,
                        includeEmptySpaces: isCustom
                    )
                }
            }
        }
        .onChange(of: mapper.layouts) {
            resumeGuide()
        }
        .onChange(of: navigator.currentStep) { _, step in
            if let step, let first = step.path.first, let last = step.path.last {
                let scale = selections.isCorporate ? 1.0 : CGFloat(spaceSize) / navigator.activePlanningSpaceSize
                mapper.scrollToPosition = CGPoint(x: (first.x + last.x) / 2.0 * scale,
                                                  y: (first.y + last.y) / 2.0 * scale)
            }
        }
        .onChange(of: showGenreOverlay) {
            Task { await reloadGenreImage() }
        }
        .onChange(of: mapper.highlightTarget) { oldValue, newValue in
            if oldValue == nil && newValue != nil {
                Task {
                    let shouldHighlight = await mapper.highlightCircle(
                        spaceSize: spaceSize
                    )
                    if !shouldHighlight {
                        if let circle = newValue {
                            let actor = DataFetcher(database: database.getTextDatabase())
                            if let mapID = await actor.mapID(forBlock: circle.blockID) {
                                let maps = database.maps()
                                let dates = database.dates()
                                if let newMap = maps.first(where: { $0.id == mapID }),
                                   let newDate = dates.first(where: { $0.id == circle.day }),
                                   selections.map?.id != newMap.id || selections.date?.id != newDate.id {
                                    selections.map = newMap
                                    selections.date = newDate
                                    return
                                }
                            }
                        }
                        mapper.highlightTarget = nil
                    }
                }
            }
        }
        .onChange(of: customEvents.loadedRevision) { _, _ in
            if authenticator.isUsingWithoutAccount, mapImage != nil, let map = selections.map {
                let mapID = map.id
                let selectedDate = selections.date?.id
                let isCustom = true
                let useHD = useHighResolutionMaps
                Task.detached {
                    await reloadMapLayouts(
                        mapID: mapID,
                        selectedDate: selectedDate,
                        useHighResolutionMaps: useHD,
                        includeEmptySpaces: isCustom
                    )
                }
            }
        }
        .onChange(of: mapper.layouts) {
            if mapper.highlightTarget != nil {
                Task {
                    _ = await mapper.highlightCircle(
                        spaceSize: spaceSize
                    )
                }
            }
        }
    }
}
