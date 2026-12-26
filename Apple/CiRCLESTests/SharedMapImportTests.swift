import Foundation
import RADiUS
import Testing
import UIKit
@testable import CiRCLES

@MainActor
final class SharedMapImportTests {

    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    private let store: CustomEventStore
    private let shareID = UUID()

    init() throws {
        store = CustomEventStore(rootURL: folder.appending(path: "Store", directoryHint: .isDirectory))
        try image(.white, width: 400, height: 300).pngData()?.write(to: folder.appending(path: "map.png"))
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    private func image(_ color: UIColor, width: Int = 60, height: Int = 80) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private func package(cuts: [UIColor?], revision: Int) async throws -> SharedMapPackage {
        let circles = try cuts.enumerated().map { index, cut in
            var circle = CustomCircle(
                id: index + 1, dayID: 1, mapID: 1, blockID: 1, blockName: "A", spaceNumber: index + 1,
                spaceNumberSuffix: -1, circleName: "Circle \(index + 1)", penName: "", descriptionText: "", memo: "",
                colorRawValue: 1, urlString: "", twitterURLString: "", pixivURLString: ""
            )
            if let cut {
                let filename = "\(revision)-\(circle.id).jpg"
                try image(cut).jpegData(compressionQuality: 0.85)?.write(to: folder.appending(path: filename))
                circle.cutImageFilename = filename
            }
            return circle
        }
        var event = CustomEvent(
            eventNumber: 100_001, name: "Test", days: [CustomDay(id: 1, label: "Day 1", date: .now)],
            maps: [SharedMapMergerTests.map], circles: circles
        )
        event.shareID = shareID
        event.revision = revision
        let file = try await SharedMapWriter(
            event: event, mapImagesDirectory: folder, cutImagesDirectory: folder
        ).write(includesCircles: true)
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        return try await SharedMapPackage.read(from: file)
    }

    private func chooseCut(_ color: UIColor, for circle: CustomCircle, in event: CustomEvent) async {
        await store.saveCircle(
            in: event.id, existingCircleID: circle.id, dayID: 1, mapID: 1, blockID: circle.blockID,
            blockName: circle.blockName, spaceNumber: circle.spaceNumber, spaceNumberSuffix: -1,
            circleName: circle.circleName, penName: "", descriptionText: "", memo: "private",
            color: .orange, cutImage: image(color)
        )
    }

    private func cutData(of circle: CustomCircle) throws -> Data {
        try Data(contentsOf: store.cutImagesURL.appending(path: try #require(circle.cutImageFilename)))
    }

    private func cutFiles() throws -> Set<String> {
        Set(try FileManager.default.contentsOfDirectory(atPath: store.cutImagesURL.path(percentEncoded: false)))
    }

    @Test func keepsAChosenCutWhenTheSenderAlsoHasOne() async throws {
        try await store.importSharedMap(try await package(cuts: [.red], revision: 1), replacing: nil)
        let imported = try #require(store.events.first)
        await chooseCut(.blue, for: imported.circles[0], in: imported)
        let chosen = try #require(store.events.first?.circles.first)
        let data = try cutData(of: chosen)
        let files = try cutFiles()

        for revision in 2...3 {
            let update = try await package(cuts: [.green], revision: revision)
            #expect(update.cutImages[1] != nil && update.cutImages[1] != data)
            try await store.importSharedMap(update, replacing: imported.id)
            let circle = try #require(store.events.first?.circles.first)
            #expect(circle.cutImageFilename == chosen.cutImageFilename)
            #expect(circle.memo == "private")
            #expect(try cutData(of: circle) == data)
            #expect(try cutFiles() == files)
        }
    }

    @Test func fillsInCutsForNewCirclesAndCirclesWithoutOne() async throws {
        try await store.importSharedMap(try await package(cuts: [nil], revision: 1), replacing: nil)
        let imported = try #require(store.events.first)
        #expect(imported.circles[0].cutImageFilename == nil)

        let update = try await package(cuts: [.red, .green], revision: 2)
        try await store.importSharedMap(update, replacing: imported.id)
        let circles = try #require(store.events.first?.circles)
        #expect(circles.count == 2)
        for circle in circles {
            #expect(try cutData(of: circle) == update.cutImages[try #require(circle.sourceID)])
        }
    }

    @Test func replacesACutWhoseFileIsMissing() async throws {
        try await store.importSharedMap(try await package(cuts: [.red], revision: 1), replacing: nil)
        let imported = try #require(store.events.first)
        let filename = try #require(imported.circles[0].cutImageFilename)
        try FileManager.default.removeItem(at: store.cutImagesURL.appending(path: filename))
        let update = try await package(cuts: [.green], revision: 2)
        try await store.importSharedMap(update, replacing: imported.id)
        #expect(try cutData(of: try #require(store.events.first?.circles.first)) == update.cutImages[1])
    }
}
