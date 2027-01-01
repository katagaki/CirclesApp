import AXiS
import Foundation
import Testing
@testable import CiRCLES

struct CircleLocationArtworkTests {
    @Test func usesTheDefaultHeadlineWhenTheMessageIsCleared() {
        let title = String(localized: "Location.Title")
        #expect(CircleLocation.headline("") == title)
        #expect(CircleLocation.headline(" \n　") == title)
        #expect(CircleLocation.headline("  新刊あります！\n東１でお待ちします  ") == "新刊あります！ 東１でお待ちします")
        #expect(CircleLocation.headline("100% handmade") == "100% handmade")
    }

    @Test(arguments: ["A", "和"])
    func keepsNamesAtOneLineHeight(_ letter: String) throws {
        let compact = try details(name: String(repeating: letter, count: 3))
        let long = try details(name: String(repeating: letter, count: 36))
        #expect(compact.size.width < long.size.width)
        #expect(long.size.width == CircleLocationDetails.maxWidth)
        #expect(long.size.height == compact.size.height)
    }

    @Test func fitsTheCutAlongsideTheOverviewWithoutMovingTheSpace() throws {
        let info = try details(name: "Test")
        var map = info.location.map
        map.entrance = CGPoint(x: 2_000, y: 200)
        let size = CGSize(width: CircleLocationDetails.maxWidth, height: 110)
        let plain = CircleLocationFrame(map: map, showsHandle: true, detailsSize: size)
        #expect(plain.cutWidth == nil)
        for cut in [CGSize(width: 211, height: 300), CGSize(width: 800, height: 300)] {
            let frame = CircleLocationFrame(map: map, showsHandle: true, detailsSize: size, cutSize: cut)
            let width = try #require(frame.cutWidth)
            #expect(width == min(100, size.height * cut.width / cut.height))
            #expect(frame.callout.width == plain.callout.width + width + CircleLocationFrame.padding)
            #expect(frame.callout.height == plain.callout.height)
            #expect(frame.callout.minX >= 24)
            #expect(frame.callout.maxX <= CircleLocationArtwork.size.width - 24)
            #expect(frame.tip == plain.tip)
            #expect(frame.transform == plain.transform)
        }
    }

    private func details(name: String) throws -> CircleLocationDetails {
        let circle = CircleSummary(
            id: 1, eventNumber: 109, blockID: 1, name: name, penName: "", day: 1, blockName: "A",
            spaceNumber: 12, spaceNumberSuffix: 0
        )
        let mapping = LayoutCatalogMapping(
            blockID: 1, spaceNumber: 12, positionX: 0, positionY: 0, layoutType: .aOnLeft
        )
        let space = CircleLocationMap.Space(layout: mapping, block: "A", size: CGSize(width: 40, height: 40))
        let map = try #require(CircleLocationMap(spaces: [space], circle: circle, suffixes: [0, 1], isCustom: false))
        let location = CircleLocation(circle: circle, date: .now, hall: "東１", handle: nil, map: map)
        return CircleLocationDetails(location: location, date: location.date, handle: nil)
    }
}
