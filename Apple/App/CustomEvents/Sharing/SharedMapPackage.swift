import Foundation
import ImageIO
import UIKit
import ZIPFoundation

struct SharedMapPackage: Sendable {

    static let maxMaps = 48
    static let maxSpaces = 60_000
    static let maxCircles = 20_000
    static let maxSide = 8_192
    static let maxID = 10_000_000

    let shareID: UUID
    let revision: Int
    let name: String
    let days: [CustomDay]
    let maps: [CustomMap]
    let circles: [CustomCircle]
    let mapImages: [Int: Data]
    let cutImages: [Int: Data]
    let thumbnails: [Int: UIImage]

    @concurrent
    static func read(from url: URL) async throws -> SharedMapPackage {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        guard let archive = try? Archive(url: url, accessMode: .read, pathEncoding: nil),
              let json = try? archive.contents(of: "manifest.json", limit: 32_000_000),
              let version = try? JSONDecoder().decode(Version.self, from: json).version else {
            throw SharedMapError.unreadable
        }
        guard version <= SharedMapManifest.currentVersion else { throw SharedMapError.newerVersion }
        guard let manifest = try? JSONDecoder().decode(SharedMapManifest.self, from: json) else {
            throw SharedMapError.unreadable
        }
        return try SharedMapPackage(manifest: manifest) { try archive.contents(of: $0, limit: $1) }
    }

    private struct Version: Decodable {
        var version: Int
    }

    init(manifest: SharedMapManifest, contents: (_ path: String, _ limit: Int) throws -> Data) throws {
        guard !manifest.maps.isEmpty, manifest.maps.count <= Self.maxMaps,
              manifest.maps.reduce(0, { $0 + $1.spaces.count }) <= Self.maxSpaces,
              manifest.circles.count <= Self.maxCircles,
              Set(manifest.maps.map(\.id)).count == manifest.maps.count,
              manifest.maps.allSatisfy(Self.isValid) else { throw SharedMapError.unreadable }

        var mapImages: [Int: Data] = [:]
        var thumbnails: [Int: UIImage] = [:]
        for map in manifest.maps {
            let data = try contents(map.image, 40_000_000)
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  Self.pixelSize(of: source) == CGSize(width: map.width, height: map.height),
                  let thumbnail = Self.thumbnail(of: source) else { throw SharedMapError.unreadable }
            mapImages[map.id] = data
            thumbnails[map.id] = thumbnail
        }

        let mapIDs = Set(manifest.maps.map(\.id))
        var circleIDs = Set<Int>()
        let validCircles = manifest.circles.filter {
            Self.isValidID($0.id) && Self.isValidID($0.blockID) && Self.isValidID($0.dayID)
                && mapIDs.contains($0.mapID) && (0...Self.maxID).contains($0.number)
                && circleIDs.insert($0.id).inserted
        }
        var cutImages: [Int: Data] = [:]
        for circle in validCircles {
            guard let path = circle.cut, let data = try? contents(path, 4_000_000),
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let size = Self.pixelSize(of: source), max(size.width, size.height) <= 2_048 else { continue }
            cutImages[circle.id] = data
        }

        let name = Self.cleaned(manifest.name)
        self.shareID = manifest.id
        self.revision = min(max(manifest.revision, 1), Self.maxID)
        self.name = name.isEmpty ? String(localized: "CustomEvents.UntitledEvent") : name
        self.days = Self.days(in: manifest)
        self.maps = manifest.maps.map(Self.map)
        self.circles = validCircles.map(Self.circle)
        self.mapImages = mapImages
        self.cutImages = cutImages
        self.thumbnails = thumbnails
    }

    private static func isValidID(_ id: Int) -> Bool {
        (1...maxID).contains(id)
    }

    private static func isValid(_ map: SharedMapManifest.Map) -> Bool {
        isValidID(map.id) && isValidID(map.dayID)
            && (1...maxSide).contains(map.width) && (1...maxSide).contains(map.height)
            && (1...maxSide).contains(map.spaceSize)
            && map.spaces.allSatisfy { isValidID($0.blockID) && (0...maxID).contains($0.number) }
    }

    private static func cleaned(_ text: String, limit: Int = 200) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(limit))
    }

    private static func webLink(_ text: String) -> String {
        let text = cleaned(text, limit: 2_000)
        guard let scheme = URL(string: text)?.scheme?.lowercased() else { return text }
        return ["http", "https"].contains(scheme) ? text : ""
    }

    private static func days(in manifest: SharedMapManifest) -> [CustomDay] {
        Set(manifest.maps.map(\.dayID)).sorted().map { id in
            let day = manifest.days.first { $0.id == id }
            let label = cleaned(day?.label ?? "")
            return CustomDay(
                id: id,
                label: label.isEmpty ? String(localized: "Shared.\(id)th.Day") : label,
                date: day.flatMap { try? SharedMapManifest.dayFormat.parse($0.date) } ?? .now
            )
        }
    }

    private static func map(_ map: SharedMapManifest.Map) -> CustomMap {
        var identifiers = Set<String>()
        let spaces = map.spaces.compactMap { space -> CustomMapSpace? in
            let name = cleaned(space.name ?? "")
            let result = CustomMapSpace(
                blockID: space.blockID, blockName: cleaned(space.block), spaceNumber: space.number,
                name: name.isEmpty ? nil : name,
                x: min(max(space.x, 0), map.width - 1), y: min(max(space.y, 0), map.height - 1),
                width: space.width.map { min(max($0, 1), map.width) },
                height: space.height.map { min(max($0, 1), map.height) },
                layoutTypeRaw: space.layout
            )
            return identifiers.insert(result.id).inserted ? result : nil
        }
        return CustomMap(
            id: map.id, dayID: map.dayID, hallName: cleaned(map.name),
            filename: "CMAP_\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))",
            imageWidth: map.width, imageHeight: map.height, spaceSize: map.spaceSize,
            supportsSubspaces: map.supportsSubspaces, spaces: spaces
        )
    }

    private static func circle(_ circle: SharedMapManifest.Circle) -> CustomCircle {
        CustomCircle(
            id: circle.id, dayID: circle.dayID, mapID: circle.mapID, blockID: circle.blockID,
            blockName: cleaned(circle.block), spaceNumber: circle.number,
            spaceNumberSuffix: (-1...2).contains(circle.suffix) ? circle.suffix : -1,
            circleName: cleaned(circle.name), penName: cleaned(circle.penName),
            descriptionText: cleaned(circle.description, limit: 5_000), memo: "",
            colorRawValue: CustomCircle.defaultColor.rawValue, cutImageFilename: nil,
            urlString: webLink(circle.url), twitterURLString: webLink(circle.twitterURL),
            pixivURLString: webLink(circle.pixivURL)
        )
    }

    private static func pixelSize(of source: CGImageSource) -> CGSize? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return CGSize(width: width, height: height)
    }

    private static func thumbnail(of source: CGImageSource) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 192
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map { UIImage(cgImage: $0) }
    }
}

private extension Archive {

    func contents(of path: String, limit: Int) throws -> Data {
        guard let entry = self[path], entry.type == .file, entry.uncompressedSize <= limit else {
            throw SharedMapError.unreadable
        }
        var data = Data()
        _ = try extract(entry) { chunk in
            guard data.count + chunk.count <= limit else { throw SharedMapError.unreadable }
            data.append(chunk)
        }
        return data
    }
}
