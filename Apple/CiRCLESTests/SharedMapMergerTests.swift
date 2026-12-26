import Foundation
import Testing
import UIKit
@testable import CiRCLES

struct SharedMapMergerTests {

    static let map = CustomMap(
        id: 1, dayID: 1, hallName: "Main", filename: "map", imageWidth: 400, imageHeight: 300,
        spaceSize: 20, supportsSubspaces: true,
        spaces: (1...9).map {
            CustomMapSpace(blockID: 1, blockName: "A", spaceNumber: $0, x: $0 * 30, y: 50, layoutTypeRaw: 1)
        }
    )

    func circle(_ id: Int, _ name: String, booth: Int, memo: String = "") -> CustomCircle {
        CustomCircle(
            id: id, dayID: 1, mapID: 1, blockID: 1, blockName: "A", spaceNumber: booth, spaceNumberSuffix: -1,
            circleName: name, penName: "", descriptionText: "", memo: memo, colorRawValue: 1,
            urlString: "", twitterURLString: "", pixivURLString: ""
        )
    }

    func event(_ circles: [CustomCircle], revision: Int = 1, importedRevision: Int? = nil) -> CustomEvent {
        var event = CustomEvent(
            eventNumber: 100_001, name: "Test", days: [CustomDay(id: 1, label: "Day 1", date: .now)],
            maps: [Self.map], circles: circles
        )
        event.revision = revision
        event.importedRevision = importedRevision
        event.advanceNextIDs()
        return event
    }

    func package(_ circles: [CustomCircle], revision: Int = 2) async throws -> SharedMapPackage {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let size = CGSize(width: Self.map.imageWidth, height: Self.map.imageHeight)
        let png = UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        try png.write(to: folder.appending(path: "map.png"))
        let file = try await SharedMapWriter(
            event: event(circles, revision: revision), mapImagesDirectory: folder, cutImagesDirectory: folder
        ).write(includesCircles: true)
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        return try await SharedMapPackage.read(from: file)
    }

    func memos(_ event: CustomEvent) -> [Int: String] {
        Dictionary(uniqueKeysWithValues: event.circles.map { ($0.spaceNumber, $0.memo) })
    }

    @Test func keepsNotesWithTheirCircleWhenLookalikesChangeOrder() async throws {
        let local = event([
            circle(1, "Same", booth: 1, memo: "only A01"), circle(2, "Same", booth: 2, memo: "only A02")
        ])
        let merger = SharedMapMerger(
            package: try await package([circle(2, "Same", booth: 2), circle(1, "Same", booth: 1)]), into: local
        )
        #expect(memos(merger.event) == [1: "only A01", 2: "only A02"])
        #expect(merger.incomingCircleIDs == [1: 1, 2: 2])
    }

    @Test func followsSourceIDsAcrossRevisionsWhenLocalIDsDiffer() async throws {
        let local = event([
            circle(1, "First", booth: 1), circle(2, "Mine", booth: 9, memo: "mine")
        ], importedRevision: 1)
        var merged = SharedMapMerger(
            package: try await package([
                circle(1, "First", booth: 1), circle(2, "Same", booth: 2), circle(3, "Same", booth: 3)
            ]),
            into: local
        ).event
        #expect(merged.circles.count == 4)
        for index in merged.circles.indices where merged.circles[index].spaceNumber != 9 {
            merged.circles[index].memo = "A\(merged.circles[index].spaceNumber)"
        }
        let next = SharedMapMerger(
            package: try await package([
                circle(3, "Same", booth: 3), circle(2, "Renamed", booth: 2), circle(1, "First", booth: 4)
            ], revision: 3),
            into: merged
        ).event
        #expect(memos(next) == [2: "A2", 3: "A3", 4: "A1", 9: "mine"])
        #expect(Set(next.circles.map(\.id)) == Set(merged.circles.map(\.id)))
    }

    @Test func leavesNotesAloneWhenTheNewCircleIsAmbiguous() async throws {
        let local = event([
            circle(1, "Same", booth: 1, memo: "one"), circle(2, "Same", booth: 2, memo: "two")
        ], importedRevision: 1)
        let merged = SharedMapMerger(package: try await package([circle(7, "Same", booth: 5)]), into: local).event
        #expect(memos(merged) == [1: "one", 2: "two", 5: ""])
    }

    @Test func doesNotTrustAnIDThatNamesAnotherCircle() async throws {
        var local = event([circle(1, "First", booth: 1, memo: "private")], importedRevision: 1)
        local.circles[0].sourceID = 1
        let merged = SharedMapMerger(package: try await package([circle(1, "Other", booth: 5)]), into: local).event
        #expect(memos(merged) == [1: "private", 5: ""])
    }

    @Test func pairsAUniqueCircleWithoutASourceID() async throws {
        let local = event([circle(8, "Only", booth: 1, memo: "note")], importedRevision: 1)
        let merged = SharedMapMerger(package: try await package([circle(3, "Only", booth: 6)]), into: local).event
        #expect(memos(merged) == [6: "note"])
        #expect(merged.circles.map(\.sourceID) == [3])
    }
}
