import AXiS
import CoreTransferable
import Foundation
import RADiUS
import SQLite
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import CiRCLES

struct CircleLocationTests {
    @Test func requiresAnAccountForOfficialLayouts() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let store = CustomEventStore(rootURL: folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        let account = Authenticator()
        func source(_ event: Int = 109, ready: Bool = true) -> CircleLocationSource {
            CircleLocationSource.current(
                authenticator: account, customEvents: store, eventNumber: event, isDataReady: ready
            )
        }

        account.isUsingWithoutAccount = false
        account.isAuthenticating = false
        #expect(source() == .loading)
        account.isReady = true
        account.token = OpenIDToken()
        #expect(source() == .needsAccount)
        let fixture = #"{"access_token":"demo","token_type":"Bearer","expires_in":"3600","refresh_token":""}"#
        account.token = try JSONDecoder().decode(OpenIDToken.self, from: Data(fixture.utf8))
        #expect(source(ready: false) == .loading)
        #expect(source() == .event(number: 109, customRevision: nil))
        #expect(source(100_001) == .unavailable)
        account.isAuthenticating = true
        #expect(source() == .needsAccount)
        account.isAuthenticating = false
        account.isUsingWithoutAccount = true
        #expect(source() == .needsAccount)
        await store.finishSharedImport(sampleEvent(), at: nil)
        #expect(source(100_001) == .loading)
        store.loadedRevision = store.revision
        #expect(source(100_001) == .event(number: 100_001, customRevision: store.revision))
        #expect(source() == .unavailable)
    }

    @Test func recognizesTheLocationMakerShortcut() {
        let identifier = "com.tsubuzaki.CiRCLES.openLocation"
        #expect(CircleTool.location.shortcutType == identifier)
        #expect(CircleTool(shortcutType: identifier) == .location)
    }

    @Test func reportsAnUnreadableCatalogInsteadOfAMissingSpace() async throws {
        let fetcher = DataFetcher(database: try Connection(.inMemory))
        let circle = CircleSummary(
            id: 2, eventNumber: 100_001, blockID: 1, name: "Circle 1", penName: "", day: 2, blockName: "A",
            spaceNumber: 12, spaceNumberSuffix: 1
        )
        await #expect(throws: SQLite.Result.self) {
            try await fetcher.circleLocation(
                for: circle, customEvent: sampleEvent(), entrances: CircleLocationEntrances(database: Database())
            )
        }
    }

    @Test func readsXProfilesAndHandles() {
        #expect(CircleLocation.xHandle("  @Circle_123 ") == "Circle_123")
        #expect(CircleLocation.xHandle("https://twitter.com/A_Studio/?lang=ja") == "A_Studio")
        #expect(CircleLocation.xHandle("x.com/Studio#profile") == "Studio")
        #expect(CircleLocation.xHandle("＠test") == "test")
        #expect(CircleLocation.xHandle("https://x.com/Studio/status/123") == nil)
        #expect(CircleLocation.xHandle("https://example.org/Studio") == nil)
        #expect(CircleLocation.xHandle("two names") == nil)
        #expect(CircleLocation.xHandle("abcdefghijklmnop") == nil)
        #expect(CircleLocation.xHandle("") == nil)
    }

    @Test func keepsSuffixesAndUnnumberedBlocksInTheFullSpaceName() {
        func circle(_ number: Int, _ suffix: Int) -> CircleSummary {
            CircleSummary(
                id: 1, eventNumber: 109, blockID: 1, name: "Test", penName: "", day: 1, blockName: "え",
                spaceNumber: number, spaceNumberSuffix: suffix
            )
        }
        #expect(circle(8, 1).spaceName == "え08b")
        #expect(circle(3, -1).spaceName == "え03")
        #expect(circle(125, 2).spaceName == "え125c")
        #expect(circle(0, -1).spaceName == "え")
    }

    @Test func placesEachPartOfASharedSpace() throws {
        let cases: [(ComiketLayout.LayoutType, CGRect)] = [
            (.aOnLeft, CGRect(x: 0, y: 0, width: 30, height: 36)),
            (.aOnRight, CGRect(x: 30, y: 0, width: 30, height: 36)),
            (.aOnTop, CGRect(x: 0, y: 0, width: 60, height: 18)),
            (.aOnBottom, CGRect(x: 0, y: 18, width: 60, height: 18))
        ]
        for (direction, expected) in cases {
            let map = try #require(layout(direction, suffix: 0, neighbors: [1, 0]))
            #expect(map.highlight == expected)
            #expect(map.target.rect.contains(map.highlight))
            let frame = makeFrame(map: map, showsHandle: true)
            #expect(frame.tip.x == frame.highlight.midX)
            #expect(frame.tip.y < frame.target.minY)
        }
        let triple = try #require(layout(.aOnBottom, suffix: 2, neighbors: [0, 2, 1]))
        #expect(triple.highlight == CGRect(x: 0, y: 0, width: 60, height: 12))
        let whole = try #require(layout(.aOnLeft, suffix: 0, neighbors: [0]))
        #expect(whole.highlight == whole.target.rect)
        let custom = try #require(layout(.aOnRight, suffix: 1, neighbors: [1], isCustom: true))
        #expect(custom.highlight == CGRect(x: 0, y: 0, width: 30, height: 36))
    }

    @Test func tapersTheCalloutToTheSelectedSpace() throws {
        for suffix in 0...2 {
            let map = try #require(layout(.aOnLeft, suffix: suffix, neighbors: [0, 1, 2]))
            for showsHandle in [true, false] {
                let frame = makeFrame(map: map, showsHandle: showsHandle)
                let outline = CircleLocationPin(frame: frame).path(in: frame.bubble).cgPath
                let pointer = frame.pointer
                let padding = CircleLocationFrame.padding
                #expect(frame.callout.insetBy(dx: padding, dy: padding).size == frame.detailsSize)
                #expect(frame.bubble.maxY < frame.ringBounds.minY)
                #expect(frame.callout.midX == frame.tip.x)
                #expect(frame.tip.x == frame.highlight.midX)
                #expect(outline.contains(CGPoint(x: frame.tip.x, y: frame.callout.maxY)))
                #expect(outline.contains(CGPoint(x: frame.tip.x, y: pointer.midY)))
                for side in [-1.0, 1.0] {
                    let offsetX = frame.tip.x + side * pointer.width / 4
                    let besideTip = CGPoint(x: offsetX, y: pointer.maxY - pointer.height / 4)
                    #expect(outline.contains(CGPoint(x: offsetX, y: pointer.minY + pointer.height / 4)))
                    #expect(!outline.contains(besideTip))
                    #expect(!frame.isCovered(CGRect(origin: besideTip, size: CGSize(width: 1, height: 1))))
                }
                #expect(outline.contains(CGPoint(x: frame.highlight.midX, y: frame.tip.y - 1)))
                #expect(!outline.contains(CGPoint(x: frame.highlight.midX, y: frame.target.minY)))
                #expect(frame.isCovered(pointer))
                let neighbor = frame.target.offsetBy(dx: frame.target.width, dy: -frame.target.height)
                let label = frame.labelArea(in: neighbor)
                #expect(!label.isEmpty)
                #expect(!frame.isCovered(label))
            }
        }
    }

    @Test func encirclesSquareAndRectangularSpacesWithoutCoveringThem() throws {
        for size in [CGSize(width: 40, height: 40), CGSize(width: 60, height: 36), CGSize(width: 36, height: 60)] {
            let map = try #require(layout(.aOnLeft, suffix: 1, neighbors: [0, 1], spaceSize: size))
            checkRing(in: makeFrame(map: map, showsHandle: false))
        }
    }

    @Test func keepsAdjacentLabelsClearOfTheRing() throws {
        let map = try #require(layout(.aOnLeft, suffix: 1, neighbors: [0, 1]))
        let frame = makeFrame(map: map, showsHandle: true)
        let space = frame.target
        let offsets: [(CGFloat, CGFloat)] = [(space.width, 0), (-space.width, 0), (0, space.height), (0, -space.height)]
        for (offsetX, offsetY) in offsets {
            let neighbor = space.offsetBy(dx: offsetX, dy: offsetY)
            let label = frame.labelArea(in: neighbor)
            #expect(!label.isEmpty)
            #expect(neighbor.contains(label))
            #expect(!label.intersects(frame.ringBounds))
        }
    }

    @Test func framesNearbyEntrancesAndUsesAnOverviewForDistantOnes() throws {
        var map = try #require(layout(.aOnLeft, suffix: 0, neighbors: [0, 1]))
        let original = makeFrame(map: map, showsHandle: true)
        #expect(original.entrance == nil)
        let door = CGPoint(x: 30, y: 280)
        map.entrance = door
        let nearby = makeFrame(map: map, showsHandle: true)
        let canvas = CGRect(origin: .zero, size: CircleLocationArtwork.size)
        let marker = try #require(nearby.entrance)
        guard case .marker(let position) = marker else {
            Issue.record("The nearby entrance should fit in the crop")
            return
        }
        #expect(position == door.applying(nearby.transform))
        let markerRect = try #require(marker.markerRect)
        #expect(canvas.contains(markerRect))
        #expect(nearby.callout.width == original.callout.width)
        #expect(!markerRect.intersects(nearby.callout))

        let farDoor = CGPoint(x: 30, y: 1_500)
        map.entrance = farDoor
        let distant = makeFrame(map: map, showsHandle: true)
        guard case .overview(let overview, let projection) = distant.entrance else {
            Issue.record("The distant entrance should be in the hall overview")
            return
        }
        let inset = CGRect(origin: .zero, size: overview)
        #expect(inset.contains(map.center.applying(projection)))
        #expect(inset.contains(farDoor.applying(projection)))
        #expect(canvas.contains(distant.callout))
        #expect(overview.height < distant.callout.height)
        let mapWidth = overview.width - 2 * CircleLocationFrame.overviewInset
        #expect(distant.callout.width == original.callout.width + mapWidth + CircleLocationFrame.padding)
        #expect(distant.entrance?.markerRect == nil)
        #expect(distant.target.size == original.target.size)
    }

    @Test func keepsTheOverviewInsideTheArtworkAtEitherEndOfAWideHall() throws {
        let canvas = CGRect(origin: .zero, size: CircleLocationArtwork.size)
        for offset in [-2_400, 2_400] {
            let other = LayoutCatalogMapping(
                blockID: 2, spaceNumber: 1, positionX: offset, positionY: 500, layoutType: .aOnLeft
            )
            let space = CircleLocationMap.Space(layout: other, block: "B", size: CGSize(width: 60, height: 36))
            let original = try #require(layout(.aOnLeft, suffix: 1, neighbors: [0, 1], extraSpaces: [space]))
            var map = original
            map.entrance = CGPoint(x: offset / 2, y: 700)
            for showsHandle in [false, true] {
                let frame = makeFrame(map: map, showsHandle: showsHandle)
                let plain = makeFrame(map: original, showsHandle: showsHandle)
                guard case .overview(let size, let projection) = frame.entrance else {
                    Issue.record("Expected an overview for the distant entrance")
                    return
                }
                #expect(canvas.insetBy(dx: 20, dy: 0).contains(frame.callout))
                #expect(frame.transform == plain.transform)
                #expect(frame.tip == plain.tip)
                let inset = CGRect(origin: .zero, size: size)
                for table in map.spaces {
                    #expect(inset.contains(table.rect.applying(projection)))
                }
            }
        }
    }

    @Test func usesTheEntranceOfTheSelectedHallAndDayOnlyForOfficialMaps() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var event = sampleEvent()
        event.maps[0].filename = "E123"
        event.maps[0].imageWidth = 680
        event.maps[0].imageHeight = 512
        event.maps[0].spaces[0].x = 278
        let file = folder.appending(path: "hall.db")
        try CustomEventDatabaseBuilder.writeTextDatabase(event: event, to: file)
        try Connection(file.path).run("UPDATE ComiketAreaWC SET name = '東2', x2 = 260, w2 = 420")
        let database = Database()
        database.textDatabaseURL = file
        database.imageDatabase = try entranceImages()
        let entrances = CircleLocationEntrances(database: database)
        let fetcher = DataFetcher(database: database.newReadOnlyTextConnection())
        let circles = await fetcher.circleSummaries([2])
        let selected = try #require(circles.first)
        let result = try await fetcher.circleLocation(for: selected, customEvent: nil, entrances: entrances)
        let official = try #require(result)
        let door = try #require(official.map.entrance)
        #expect(official.hall == "東2")
        #expect((440...600).contains(door.x))
        #expect((352...512).contains(door.y))
        let otherDay = try await entrances.nearest(to: official.map, in: nil, hall: .east123, day: 1)
        #expect(otherDay == nil)
        let imported = try await fetcher.circleLocation(for: selected, customEvent: event, entrances: entrances)
        let custom = try #require(imported)
        #expect(custom.map.entrance == nil)
        #expect(custom.hall == "East")
    }

    @Test func mapsOnlyTheSelectedDayAndExportsAnOpaqueLandscapePNG() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await checkLocation(in: folder)
    }
}

private extension CircleLocationTests {
    func checkRing(in frame: CircleLocationFrame) {
        let ink = CircleLocationRing().path(in: frame.ring).cgPath
        let border = ink.copy(
            strokingWithWidth: CircleLocationRing.borderWidth, lineCap: .round, lineJoin: .round, miterLimit: 1
        )
        let space = CGPath(rect: frame.target, transform: nil)
        #expect(!ink.intersects(space))
        #expect(!border.intersects(space))
        #expect(frame.ringBounds.contains(border.boundingBoxOfPath))
        let radius = frame.ring.width / 2
        for degrees in stride(from: 0, to: 360, by: 10) {
            let angle = CGFloat(degrees) * .pi / 180
            let point = CGPoint(x: frame.target.midX + cos(angle) * radius, y: frame.target.midY + sin(angle) * radius)
            #expect(ink.contains(point))
        }
    }

    func entranceImages() throws -> Connection {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 680, height: 512), format: format)
        let blank = renderer.pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 680, height: 512))
        }
        let image = renderer.pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 680, height: 512))
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 480, width: 680, height: 32))
            UIColor.white.setFill()
            context.fill(CGRect(x: 90, y: 480, width: 164, height: 32))
            context.fill(CGRect(x: 440, y: 480, width: 160, height: 32))
        }
        let images = try Connection(.inMemory)
        try images.execute("CREATE TABLE ComiketCommonImage (name TEXT, image BLOB)")
        let table = Table("ComiketCommonImage")
        let name = SQLite.Expression<String>("name")
        let data = SQLite.Expression<Data>("image")
        try images.run(table.insert(name <- "LWMP1E123", data <- blank))
        try images.run(table.insert(name <- "LWMP2E123", data <- image))
        return images
    }

    func checkLocation(in folder: URL) async throws {
        let database = Database()
        let entrances = CircleLocationEntrances(database: database)
        let file = folder.appending(path: "catalog.db")
        let event = sampleEvent()
        try CustomEventDatabaseBuilder.writeTextDatabase(event: event, to: file)
        database.textDatabaseURL = file
        let fetcher = DataFetcher(database: database.newReadOnlyTextConnection())
        let matches = await fetcher.circles(containing: "A12b")
        let summaries = await fetcher.circleSummaries(matches)
        let selected = try #require(summaries.first)
        #expect(selected.spaceName == "A12b")
        let result = try await fetcher.circleLocation(for: selected, customEvent: event, entrances: entrances)
        let location = try #require(result)
        #expect(location.hall == "East")
        #expect(location.handle == "Example")
        #expect(location.circle.day == 2)
        #expect(location.map.highlight == CGRect(x: 10, y: 20, width: 30, height: 36))
        let poster = CircleLocationArtwork(
            location: location, date: location.date, handle: location.handle, cut: nil, message: "Test"
        )
        let image = try #require(poster.image())
        let png = try await CircleLocationImage(image: image).exported(as: .png)
        let raster = try #require(UIImage(data: png)?.cgImage)
        #expect(raster.width == 1600)
        #expect(raster.height == 1200)
        #expect([CGImageAlphaInfo.none, .noneSkipFirst, .noneSkipLast].contains(raster.alphaInfo))
        let official = try await fetcher.circleLocation(for: selected, customEvent: nil, entrances: entrances)
        #expect(official?.map.highlight == CGRect(x: 10, y: 20, width: 20, height: 40))
        var mismatched = event
        mismatched.eventNumber += 1
        #expect(try await fetcher.circleLocation(for: selected, customEvent: mismatched, entrances: entrances) == nil)
        var moved = event
        moved.circles[1].spaceNumber = 13
        #expect(try await fetcher.circleLocation(for: selected, customEvent: moved, entrances: entrances) == nil)
        var unmapped = event
        unmapped.maps[0].spaces = []
        #expect(try await fetcher.circleLocation(for: selected, customEvent: unmapped, entrances: entrances) == nil)
    }

    private func makeFrame(map: CircleLocationMap, showsHandle: Bool) -> CircleLocationFrame {
        let details = showsHandle ? CGSize(width: 424, height: 130) : CGSize(width: 284, height: 80)
        return CircleLocationFrame(map: map, showsHandle: showsHandle, detailsSize: details)
    }

    func layout(
        _ direction: ComiketLayout.LayoutType, suffix: Int, neighbors: [Int], isCustom: Bool = false,
        extraSpaces: [CircleLocationMap.Space] = [], spaceSize: CGSize = CGSize(width: 60, height: 36)
    ) -> CircleLocationMap? {
        let circle = CircleSummary(
            id: 1, eventNumber: 109, blockID: 1, name: "Test", penName: "", day: 1, blockName: "A",
            spaceNumber: 12, spaceNumberSuffix: suffix
        )
        let mapping = LayoutCatalogMapping(
            blockID: 1, spaceNumber: 12, positionX: 0, positionY: 0, layoutType: direction
        )
        let space = CircleLocationMap.Space(layout: mapping, block: "A", size: spaceSize)
        return CircleLocationMap(spaces: [space] + extraSpaces, circle: circle, suffixes: neighbors, isCustom: isCustom)
    }

    func sampleEvent() -> CustomEvent {
        let space = CustomMapSpace(
            blockID: 1, blockName: "A", spaceNumber: 12, x: 10, y: 20, width: 60, height: 36, layoutTypeRaw: 3
        )
        let map = CustomMap(
            id: 1, dayID: 2, hallName: "East", filename: "east", imageWidth: 240, imageHeight: 240,
            spaceSize: 40, supportsSubspaces: true, spaces: [space]
        )
        let circles = [0, 1, 2].map { suffix in
            CustomCircle(
                id: suffix + 1, dayID: suffix == 2 ? 1 : 2, mapID: 1, blockID: 1, blockName: "A",
                spaceNumber: 12, spaceNumberSuffix: suffix, circleName: "Circle \(suffix)", penName: "",
                descriptionText: "", memo: "Private", colorRawValue: 1, urlString: "",
                twitterURLString: "https://x.com/Example", pixivURLString: ""
            )
        }
        return CustomEvent(
            eventNumber: 100_001, name: "Event", days: [CustomDay(id: 2, label: "", date: .now)],
            maps: [map], circles: circles
        )
    }
}
