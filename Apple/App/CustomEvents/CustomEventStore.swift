import AXiS
import CoreGraphics
import Foundation
import Observation
import RADiUS
import UIKit

@Observable
@MainActor
final class CustomEventStore {

    struct ImportedMapPage: Sendable {
        let cgImage: CGImage
        let detection: DetectionResult
        let dayID: Int
        let dayLabel: String
        let hallName: String
        let supportsSubspaces: Bool
    }

    enum StorageFailure {
        case unreadable, notSaved
    }

    private struct Manifest: Codable {
        var events: [CustomEvent]
        var activeEventID: UUID?
        var nextEventNumber: Int
    }

    private(set) var events: [CustomEvent] = []
    var activeEventID: UUID?
    private(set) var revision: Int = 0
    var loadedRevision: Int = 0
    var storageFailure: StorageFailure?

    @ObservationIgnored private var nextEventNumber: Int = 100_001
    @ObservationIgnored private var isManifestLocked = false

    private static let baseEventNumber = 100_001

    @ObservationIgnored private let rootURL: URL
    @ObservationIgnored let mapImagesURL: URL
    @ObservationIgnored let cutImagesURL: URL
    @ObservationIgnored private let databasesURL: URL
    @ObservationIgnored private let manifestURL: URL

    init(rootURL: URL = .documentsDirectory.appending(path: "CustomEvents", directoryHint: .isDirectory)) {
        self.rootURL = rootURL
        mapImagesURL = rootURL.appending(path: "Maps", directoryHint: .isDirectory)
        cutImagesURL = rootURL.appending(path: "Cuts", directoryHint: .isDirectory)
        databasesURL = rootURL.appending(path: "Databases", directoryHint: .isDirectory)
        manifestURL = rootURL.appending(path: "custom_events.json")

        let fm = FileManager.default
        try? fm.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: mapImagesURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: cutImagesURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: databasesURL, withIntermediateDirectories: true)

        loadManifest()
    }

    var activeEvent: CustomEvent? {
        if let activeEventID, let match = events.first(where: { $0.id == activeEventID }) {
            return match
        }
        return events.first
    }

    var hasAnyMaps: Bool {
        events.contains { !$0.maps.isEmpty }
    }

    func textDatabaseURL(for eventNumber: Int) -> URL {
        databasesURL.appending(path: "custom_\(eventNumber).db")
    }

    func imageDatabaseURL(for eventNumber: Int) -> URL {
        databasesURL.appending(path: "custom_\(eventNumber)_images.db")
    }

    func cutImage(for circle: CustomCircle) -> UIImage? {
        guard let filename = circle.cutImageFilename else { return nil }
        let url = cutImagesURL.appending(path: filename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func spaceSize(forMapID mapID: Int?) -> Int {
        guard let mapID, let map = activeEvent?.maps.first(where: { $0.id == mapID }) else {
            return 40
        }
        return map.spaceSize
    }

    func customMap(id mapID: Int) -> CustomMap? {
        activeEvent?.maps.first(where: { $0.id == mapID })
    }

    func customCircle(id circleID: Int) -> CustomCircle? {
        activeEvent?.circles.first(where: { $0.id == circleID })
    }

    func customSpace(mapID: Int, blockID: Int, spaceNumber: Int) -> CustomMapSpace? {
        customMap(id: mapID)?.spaces.first(where: { $0.blockID == blockID && $0.spaceNumber == spaceNumber })
    }

    func dayLabel(for dayID: Int, in event: CustomEvent? = nil) -> String {
        let target = event ?? activeEvent
        if let day = target?.days.first(where: { $0.id == dayID }), !day.label.isEmpty {
            return day.label
        }
        return String(localized: "Shared.\(dayID)th.Day")
    }

    func selectEvent(_ eventID: UUID) {
        guard events.contains(where: { $0.id == eventID }) else { return }
        activeEventID = eventID
        saveManifest()
        revision += 1
    }

    func importMaps(
        eventID: UUID?,
        eventName: String,
        pages: [ImportedMapPage]
    ) async -> (event: CustomEvent, firstMap: CustomMap)? {
        guard !pages.isEmpty else { return nil }

        var targetEvent: CustomEvent
        var isNewEvent = false
        if let eventID, let existing = events.first(where: { $0.id == eventID }) {
            targetEvent = existing
        } else {
            let trimmed = eventName.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalName = trimmed.isEmpty ? String(localized: "CustomEvents.UntitledEvent") : trimmed
            targetEvent = CustomEvent(eventNumber: takeEventNumber(), name: finalName)
            isNewEvent = true
        }

        let mapImagesDir = self.mapImagesURL
        var firstAddedMap: CustomMap?

        for page in pages {
            let startingBlockID = targetEvent.nextBlockID
            let normalized = await Task.detached(priority: .userInitiated) {
                CustomEventDatabaseBuilder.normalizeMap(
                    cgImage: page.cgImage,
                    result: page.detection,
                    startingBlockID: startingBlockID
                )
            }.value
            guard let (asset, nextBlockID) = normalized else { continue }
            targetEvent.nextBlockID = nextBlockID

            if !targetEvent.days.contains(where: { $0.id == page.dayID }) {
                let dayLabel = page.dayLabel.trimmingCharacters(in: .whitespacesAndNewlines)
                targetEvent.days.append(
                    CustomDay(
                        id: page.dayID,
                        label: dayLabel.isEmpty ? String(localized: "Shared.\(page.dayID)th.Day") : dayLabel,
                        date: .now
                    )
                )
                targetEvent.days.sort(by: { $0.id < $1.id })
            }

            let mapID = targetEvent.nextMapID
            targetEvent.nextMapID += 1
            let filename = "CMAP_\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"
            let pngURL = mapImagesDir.appending(path: "\(filename).png")
            try? asset.pngData.write(to: pngURL, options: .atomic)

            let hallName = page.hallName.trimmingCharacters(in: .whitespacesAndNewlines)
            let customMap = CustomMap(
                id: mapID,
                dayID: page.dayID,
                hallName: hallName.isEmpty ? String(localized: "CustomEvents.MapNumber.\(mapID)") : hallName,
                filename: filename,
                imageWidth: asset.width,
                imageHeight: asset.height,
                spaceSize: asset.spaceSize,
                supportsSubspaces: page.supportsSubspaces,
                spaces: asset.spaces
            )
            targetEvent.maps.append(customMap)
            if firstAddedMap == nil {
                firstAddedMap = customMap
            }
        }

        guard let firstAddedMap else { return nil }
        if !isNewEvent { targetEvent.revision = (targetEvent.revision ?? 1) + 1 }

        if isNewEvent {
            events.append(targetEvent)
        } else if let idx = events.firstIndex(where: { $0.id == targetEvent.id }) {
            events[idx] = targetEvent
        }
        activeEventID = targetEvent.id
        saveManifest()
        await rebuildDatabases(for: targetEvent, includeImages: true)
        revision += 1
        return (targetEvent, firstAddedMap)
    }

    @discardableResult
    func saveCircle(
        in eventID: UUID,
        existingCircleID: Int? = nil,
        dayID: Int,
        mapID: Int,
        blockID: Int,
        blockName: String,
        spaceNumber: Int,
        spaceNumberSuffix: Int,
        circleName: String,
        penName: String,
        descriptionText: String,
        memo: String,
        color: WebCatalogColor,
        cutImage: UIImage?,
        removeExistingCut: Bool = false,
        urlString: String = "",
        twitterURLString: String = "",
        pixivURLString: String = ""
    ) async -> CustomCircle? {
        guard let idx = events.firstIndex(where: { $0.id == eventID }) else { return nil }
        var event = events[idx]

        let circleID: Int
        var sourceID: Int?
        var previousCutFilename: String?
        if let existingCircleID, let existing = event.circles.first(where: { $0.id == existingCircleID }) {
            circleID = existing.id
            sourceID = existing.sourceID
            previousCutFilename = existing.cutImageFilename
        } else {
            circleID = event.nextCircleID
            event.nextCircleID += 1
        }

        var cutFilename = removeExistingCut ? nil : previousCutFilename
        var imagesChanged = removeExistingCut && previousCutFilename != nil

        if let cutImage {
            let scaled = Self.resizedCutImage(cutImage)
            if let jpeg = scaled.jpegData(compressionQuality: 0.85) {
                let filename = "CUT_\(event.eventNumber)_\(circleID)_\(UUID().uuidString.prefix(8)).jpg"
                let url = cutImagesURL.appending(path: filename)
                try? jpeg.write(to: url, options: .atomic)
                if let old = previousCutFilename {
                    try? FileManager.default.removeItem(at: cutImagesURL.appending(path: old))
                }
                cutFilename = filename
                imagesChanged = true
            }
        } else if removeExistingCut, let old = previousCutFilename {
            try? FileManager.default.removeItem(at: cutImagesURL.appending(path: old))
        }

        let circle = CustomCircle(
            id: circleID,
            sourceID: sourceID,
            dayID: dayID,
            mapID: mapID,
            blockID: blockID,
            blockName: blockName,
            spaceNumber: spaceNumber,
            spaceNumberSuffix: spaceNumberSuffix,
            circleName: circleName.trimmingCharacters(in: .whitespacesAndNewlines),
            penName: penName.trimmingCharacters(in: .whitespacesAndNewlines),
            descriptionText: descriptionText.trimmingCharacters(in: .whitespacesAndNewlines),
            memo: memo.trimmingCharacters(in: .whitespacesAndNewlines),
            colorRawValue: color.rawValue,
            cutImageFilename: cutFilename,
            urlString: urlString.trimmingCharacters(in: .whitespacesAndNewlines),
            twitterURLString: twitterURLString.trimmingCharacters(in: .whitespacesAndNewlines),
            pixivURLString: pixivURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        if let existingIdx = event.circles.firstIndex(where: { $0.id == circleID }) {
            event.circles[existingIdx] = circle
        } else {
            event.circles.append(circle)
        }

        events[idx] = event
        saveManifest()
        await rebuildDatabases(for: event, includeImages: imagesChanged)
        revision += 1
        return circle
    }

    func updateCircleFavorite(
        in eventID: UUID,
        circleID: Int,
        color: WebCatalogColor,
        memo: String
    ) async {
        guard let idx = events.firstIndex(where: { $0.id == eventID }),
              let circleIdx = events[idx].circles.firstIndex(where: { $0.id == circleID }) else { return }
        events[idx].circles[circleIdx].colorRawValue = color.rawValue
        events[idx].circles[circleIdx].memo = memo.trimmingCharacters(in: .whitespacesAndNewlines)
        saveManifest()
        revision += 1
    }

    func deleteCircle(in eventID: UUID, circleID: Int) async {
        guard let idx = events.firstIndex(where: { $0.id == eventID }) else { return }
        var event = events[idx]
        var removedCut = false
        if let circle = event.circles.first(where: { $0.id == circleID }),
           let cut = circle.cutImageFilename {
            try? FileManager.default.removeItem(at: cutImagesURL.appending(path: cut))
            removedCut = true
        }
        event.circles.removeAll(where: { $0.id == circleID })
        events[idx] = event
        saveManifest()
        await rebuildDatabases(for: event, includeImages: removedCut)
        revision += 1
    }

    func mapImage(for map: CustomMap) -> UIImage? {
        UIImage(contentsOfFile: mapImagesURL.appending(path: "\(map.filename).png").path(percentEncoded: false))
    }

    func updateSpaces(in eventID: UUID, mapID: Int, areas: [MapArea]) async {
        guard let idx = events.firstIndex(where: { $0.id == eventID }),
              let mapIdx = events[idx].maps.firstIndex(where: { $0.id == mapID }) else { return }
        var event = events[idx]
        var builder = CustomMapSpaceBuilder(nextBlockID: event.nextBlockID, existing: event.maps[mapIdx].spaces)
        var movedSpaces: [String: CustomMapSpace] = [:]

        for area in areas.filter(\.keepsOrigin) + areas.filter({ !$0.keepsOrigin }) {
            let identifier = area.identifier ?? (blockName: "?", spaceNumber: 1)
            let space = builder.add(
                rect: area.rect,
                blockID: area.keepsOrigin ? area.origin?.blockID : nil,
                blockName: identifier.blockName,
                spaceNumber: identifier.spaceNumber,
                name: area.name,
                layoutTypeRaw: area.layoutTypeRaw
            )
            if let origin = area.origin, let blockID = origin.blockID {
                movedSpaces["\(blockID)-\(origin.spaceNumber)"] = space
            }
        }

        event.maps[mapIdx].spaces = builder.spaces
        event.nextBlockID = builder.nextBlockID
        event.revision = (event.revision ?? 1) + 1
        for circleIdx in event.circles.indices where event.circles[circleIdx].mapID == mapID {
            let circle = event.circles[circleIdx]
            guard let space = movedSpaces["\(circle.blockID)-\(circle.spaceNumber)"] else { continue }
            event.circles[circleIdx].blockID = space.blockID
            event.circles[circleIdx].blockName = space.blockName
            event.circles[circleIdx].spaceNumber = space.spaceNumber
            if space.spaceNumber == 0 { event.circles[circleIdx].spaceNumberSuffix = -1 }
        }

        events[idx] = event
        saveManifest()
        await rebuildDatabases(for: event, includeImages: false)
        revision += 1
    }

    func deleteMap(in eventID: UUID, mapID: Int) async {
        guard let idx = events.firstIndex(where: { $0.id == eventID }) else { return }
        var event = events[idx]
        if let map = event.maps.first(where: { $0.id == mapID }) {
            try? FileManager.default.removeItem(at: mapImagesURL.appending(path: "\(map.filename).png"))
        }
        event.maps.removeAll(where: { $0.id == mapID })
        event.revision = (event.revision ?? 1) + 1
        let removedCircles = event.circles.filter { $0.mapID == mapID }
        for circle in removedCircles {
            if let cut = circle.cutImageFilename {
                try? FileManager.default.removeItem(at: cutImagesURL.appending(path: cut))
            }
        }
        event.circles.removeAll(where: { $0.mapID == mapID })

        let usedDays = Set(event.maps.map(\.dayID))
        event.days.removeAll(where: { !usedDays.contains($0.id) })

        if event.maps.isEmpty {
            await deleteEvent(eventID)
            return
        }
        events[idx] = event
        saveManifest()
        await rebuildDatabases(for: event, includeImages: true)
        revision += 1
    }

    func deleteEvent(_ eventID: UUID) async {
        guard let idx = events.firstIndex(where: { $0.id == eventID }) else { return }
        let event = events.remove(at: idx)
        for map in event.maps {
            try? FileManager.default.removeItem(at: mapImagesURL.appending(path: "\(map.filename).png"))
        }
        for circle in event.circles {
            if let cut = circle.cutImageFilename {
                try? FileManager.default.removeItem(at: cutImagesURL.appending(path: cut))
            }
        }
        try? FileManager.default.removeItem(at: textDatabaseURL(for: event.eventNumber))
        try? FileManager.default.removeItem(at: imageDatabaseURL(for: event.eventNumber))
        if activeEventID == eventID {
            activeEventID = events.first?.id
        }
        saveManifest()
        revision += 1
    }

    func setSharedLink(_ link: CustomEventLink?, for eventID: UUID) {
        guard let index = events.firstIndex(where: { $0.id == eventID }) else { return }
        events[index].sharedLink = link
        saveManifest()
    }

    func setGalleryEntry(_ entry: CustomEventGalleryEntry?, for eventID: UUID) {
        guard let index = events.firstIndex(where: { $0.id == eventID }) else { return }
        events[index].galleryEntry = entry
        saveManifest()
    }

    func takeEventNumber() -> Int {
        defer { nextEventNumber += 1 }
        return nextEventNumber
    }

    func finishSharedImport(_ event: CustomEvent, at index: Int?) async {
        if let index {
            events[index] = event
        } else {
            events.append(event)
        }
        activeEventID = event.id
        saveManifest()
        await rebuildDatabases(for: event, includeImages: true)
        revision += 1
    }

    func ensureDatabasesExist(for event: CustomEvent) async {
        let fm = FileManager.default
        let textURL = textDatabaseURL(for: event.eventNumber)
        let imageURL = imageDatabaseURL(for: event.eventNumber)
        let missingText = !fm.fileExists(atPath: textURL.path(percentEncoded: false))
        let missingImages = !fm.fileExists(atPath: imageURL.path(percentEncoded: false))
        if missingText || missingImages {
            await rebuildDatabases(for: event, includeImages: missingImages)
        }
    }

    private func rebuildDatabases(for event: CustomEvent, includeImages: Bool) async {
        let textURL = textDatabaseURL(for: event.eventNumber)
        let imageURL = imageDatabaseURL(for: event.eventNumber)
        let mapImagesDir = mapImagesURL
        let cutImagesDir = cutImagesURL
        await Task.detached(priority: .userInitiated) {
            try? CustomEventDatabaseBuilder.writeTextDatabase(event: event, to: textURL)
            if includeImages {
                try? CustomEventDatabaseBuilder.writeImageDatabase(
                    event: event,
                    mapImagesDirectory: mapImagesDir,
                    cutImagesDirectory: cutImagesDir,
                    to: imageURL
                )
            }
        }.value
    }

    private func loadManifest() {
        let data: Data
        do {
            data = try Data(contentsOf: manifestURL)
        } catch CocoaError.fileReadNoSuchFile {
            return
        } catch {
            isManifestLocked = true
            reportUnreadableManifest()
            return
        }
        guard let manifest = try? JSONDecoder().decode(Manifest.self, from: data) else {
            setManifestAside()
            reportUnreadableManifest()
            return
        }
        events = manifest.events.map { event in
            var event = event
            event.shareID = event.shareID ?? event.id
            event.revision = event.revision ?? 1
            return event
        }
        activeEventID = manifest.activeEventID ?? manifest.events.first?.id
        nextEventNumber = max(manifest.nextEventNumber, Self.baseEventNumber)
    }

    func reloadIfLocked() {
        guard isManifestLocked else { return }
        isManifestLocked = false
        storageFailure = nil
        loadManifest()
        revision += 1
    }

    private func setManifestAside() {
        let name = "custom_events_unreadable_\(Int(Date.now.timeIntervalSince1970)).json"
        do {
            try FileManager.default.moveItem(at: manifestURL, to: rootURL.appending(path: name))
        } catch {
            isManifestLocked = true
        }
    }

    private func reportUnreadableManifest() {
        storageFailure = .unreadable
        let files = (try? FileManager.default.contentsOfDirectory(atPath: databasesURL.path(percentEncoded: false))) ?? []
        let usedNumbers = files.compactMap { $0.wholeMatch(of: /custom_(\d+)\.db/).flatMap { Int($0.1) } }
        nextEventNumber = max(nextEventNumber, (usedNumbers.max() ?? 0) + 1)
    }

    private func saveManifest() {
        guard !isManifestLocked else {
            storageFailure = .notSaved
            return
        }
        let manifest = Manifest(
            events: events,
            activeEventID: activeEventID,
            nextEventNumber: nextEventNumber
        )
        do {
            try JSONEncoder().encode(manifest).write(to: manifestURL, options: .atomic)
        } catch {
            storageFailure = .notSaved
        }
    }

    private static func resizedCutImage(_ image: UIImage) -> UIImage {
        let maxDim: CGFloat = 720.0
        let size = image.size
        guard max(size.width, size.height) > maxDim else { return image }
        let scale = maxDim / max(size.width, size.height)
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
