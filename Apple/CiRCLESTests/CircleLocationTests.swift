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
            try await fetcher.circleLocation(for: circle, customEvent: sampleEvent())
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
            let frame = CircleLocationFrame(map: map, showsHandle: true)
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

    @Test func keepsSpaceCornersAndAdjacentLabelsClearOfTheRing() throws {
        let map = try #require(layout(.aOnLeft, suffix: 1, neighbors: [0, 1]))
        let frame = CircleLocationFrame(map: map, showsHandle: true)
        let space = frame.target
        let stroke = CircleLocationFrame.ringStrokeWidth / 2
        let inside = CGPath(ellipseIn: frame.ring.insetBy(dx: stroke, dy: stroke), transform: nil)
        #expect(inside.contains(CGPoint(x: space.minX + 1, y: space.minY + 1)))
        #expect(inside.contains(CGPoint(x: space.maxX - 1, y: space.maxY - 1)))
        let offsets: [(CGFloat, CGFloat)] = [(space.width, 0), (-space.width, 0), (0, space.height), (0, -space.height)]
        for (offsetX, offsetY) in offsets {
            let neighbor = space.offsetBy(dx: offsetX, dy: offsetY)
            let label = frame.labelArea(in: neighbor)
            #expect(!label.isEmpty)
            #expect(neighbor.contains(label))
            #expect(!label.intersects(frame.ring.insetBy(dx: -stroke, dy: -stroke)))
        }
    }

    @Test func mapsOnlyTheSelectedDayAndExportsAnOpaqueLandscapePNG() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await checkLocation(in: folder)
    }

    private func checkLocation(in folder: URL) async throws {
        let database = Database()
        let file = folder.appending(path: "catalog.db")
        let event = sampleEvent()
        try CustomEventDatabaseBuilder.writeTextDatabase(event: event, to: file)
        database.textDatabaseURL = file
        let fetcher = DataFetcher(database: database.newReadOnlyTextConnection())
        let matches = await fetcher.circles(containing: "A12b")
        let summaries = await fetcher.circleSummaries(matches)
        let selected = try #require(summaries.first)
        #expect(selected.spaceName == "A12b")
        let result = try await fetcher.circleLocation(for: selected, customEvent: event)
        let location = try #require(result)
        #expect(location.hall == "East")
        #expect(location.handle == "Example")
        #expect(location.circle.day == 2)
        #expect(location.map.highlight == CGRect(x: 10, y: 20, width: 30, height: 36))
        let poster = CircleLocationArtwork(location: location, date: location.date, handle: location.handle)
        let image = try #require(poster.image())
        let png = try await CircleLocationImage(image: image).exported(as: .png)
        let raster = try #require(UIImage(data: png)?.cgImage)
        #expect(raster.width == 1600)
        #expect(raster.height == 1200)
        #expect([CGImageAlphaInfo.none, .noneSkipFirst, .noneSkipLast].contains(raster.alphaInfo))
        let official = try await fetcher.circleLocation(for: selected, customEvent: nil)
        #expect(official?.map.highlight == CGRect(x: 10, y: 20, width: 20, height: 40))
        var mismatched = event
        mismatched.eventNumber += 1
        #expect(try await fetcher.circleLocation(for: selected, customEvent: mismatched) == nil)
        var moved = event
        moved.circles[1].spaceNumber = 13
        #expect(try await fetcher.circleLocation(for: selected, customEvent: moved) == nil)
        var unmapped = event
        unmapped.maps[0].spaces = []
        #expect(try await fetcher.circleLocation(for: selected, customEvent: unmapped) == nil)
    }

    private func layout(
        _ direction: ComiketLayout.LayoutType, suffix: Int, neighbors: [Int], isCustom: Bool = false
    ) -> CircleLocationMap? {
        let circle = CircleSummary(
            id: 1, eventNumber: 109, blockID: 1, name: "Test", penName: "", day: 1, blockName: "A",
            spaceNumber: 12, spaceNumberSuffix: suffix
        )
        let mapping = LayoutCatalogMapping(
            blockID: 1, spaceNumber: 12, positionX: 0, positionY: 0, layoutType: direction
        )
        let space = CircleLocationMap.Space(layout: mapping, block: "A", size: CGSize(width: 60, height: 36))
        return CircleLocationMap(spaces: [space], circle: circle, suffixes: neighbors, isCustom: isCustom)
    }

    private func sampleEvent() -> CustomEvent {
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
