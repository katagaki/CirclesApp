import Foundation
import ORBiT
import UIKit

extension CustomEventStore {

    func sharedMapWriter(for event: CustomEvent) -> SharedMapWriter {
        SharedMapWriter(event: event, mapImagesDirectory: mapImagesURL, cutImagesDirectory: cutImagesURL)
    }

    func event(sharedAs shareID: UUID) -> CustomEvent? {
        events.first { ($0.shareID ?? $0.id) == shareID }
    }

    func importSharedMap(_ package: SharedMapPackage, replacing eventID: UUID?) async throws {
        do {
            try await writeMapImages(of: package)
        } catch {
            removeMapImages(package.maps)
            throw error
        }

        var event: CustomEvent
        var circleIDs = Dictionary(uniqueKeysWithValues: package.circles.map { ($0.id, $0.id) })
        let existingIndex = events.firstIndex { $0.id == eventID }
        if let existingIndex {
            let merger = SharedMapMerger(package: package, into: events[existingIndex])
            event = merger.event
            circleIDs = merger.incomingCircleIDs
            removeMapImages(events[existingIndex].maps)
        } else {
            event = CustomEvent(package: package, eventNumber: takeEventNumber())
            if self.event(sharedAs: package.shareID) == nil { event.shareID = package.shareID }
        }

        for (incomingID, circleID) in circleIDs {
            guard let data = package.cutImages[incomingID],
                  let index = event.circles.firstIndex(where: { $0.id == circleID }),
                  !hasCutImage(event.circles[index]) else { continue }
            let filename = "CUT_\(event.eventNumber)_\(circleID)_\(UUID().uuidString.prefix(8)).jpg"
            let url = cutImagesURL.appending(path: filename)
            guard (try? data.write(to: url, options: .atomic)) != nil else { continue }
            event.circles[index].cutImageFilename = filename
        }

        await finishSharedImport(event, at: existingIndex)
    }

    func withdraw(_ eventID: UUID, using sharedBuys: SharedBuysSession) async throws {
        guard let event = events.first(where: { $0.id == eventID }) else { return }
        if let link = event.sharedLink, !link.isExpired {
            try await sharedBuys.mapLinkRelay().delete(link.link)
            setSharedLink(nil, for: eventID)
        }
        if let entry = event.galleryEntry {
            try await sharedBuys.mapGalleryRelay().withdraw(entry.listing)
            setGalleryEntry(nil, for: eventID)
        }
    }

    private func hasCutImage(_ circle: CustomCircle) -> Bool {
        guard let filename = circle.cutImageFilename else { return false }
        return FileManager.default.fileExists(
            atPath: cutImagesURL.appending(path: filename).path(percentEncoded: false)
        )
    }

    private func writeMapImages(of package: SharedMapPackage) async throws {
        let directory = mapImagesURL
        try await Task.detached(priority: .userInitiated) {
            for map in package.maps {
                try autoreleasepool {
                    guard let data = package.mapImages[map.id], let png = UIImage(data: data)?.pngData() else {
                        throw SharedMapError.unreadable
                    }
                    try png.write(to: directory.appending(path: "\(map.filename).png"), options: .atomic)
                }
            }
        }.value
    }

    private func removeMapImages(_ maps: [CustomMap]) {
        for map in maps {
            try? FileManager.default.removeItem(at: mapImagesURL.appending(path: "\(map.filename).png"))
        }
    }
}

private extension CustomEvent {

    init(package: SharedMapPackage, eventNumber: Int) {
        self.init(
            eventNumber: eventNumber, name: package.name, days: package.days,
            maps: package.maps, circles: package.circles.map { circle in
                var circle = circle
                circle.sourceID = circle.id
                return circle
            }
        )
        revision = package.revision
        importedRevision = package.revision
        advanceNextIDs()
    }
}
