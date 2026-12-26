import Foundation
import UIKit
import WebP
import ZIPFoundation

struct SharedMapWriter: Sendable {

    static let maxLosslessBytes = 3_000_000

    let event: CustomEvent
    let mapImagesDirectory: URL
    let cutImagesDirectory: URL

    @concurrent
    func write(includesCircles: Bool) async throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "SharedMaps/\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "\(fileName).circlesmap")
        let archive = try Archive(url: url, accessMode: .create)

        var manifest = SharedMapManifest(event: event, includesCircles: includesCircles)
        for (map, entry) in zip(event.maps, manifest.maps) {
            try Task.checkCancellation()
            try add(try mapImage(map), as: entry.image, to: archive)
        }
        for index in manifest.circles.indices {
            guard let path = manifest.circles[index].cut else { continue }
            if let cut = event.circles[index].cutImageFilename,
               let data = try? Data(contentsOf: cutImagesDirectory.appending(path: cut)) {
                try add(data, as: path, to: archive)
            } else {
                manifest.circles[index].cut = nil
            }
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        try add(try encoder.encode(manifest), as: "manifest.json", method: .deflate, to: archive)
        return url
    }

    private var fileName: String {
        let forbidden = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.newlines).union(.controlCharacters)
        let name = event.name
            .components(separatedBy: forbidden)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".")))
        return name.isEmpty ? "Map" : String(name.prefix(60))
    }

    private func mapImage(_ map: CustomMap) throws -> Data {
        let url = mapImagesDirectory.appending(path: "\(map.filename).png")
        guard let image = UIImage(contentsOfFile: url.path(percentEncoded: false)) else {
            throw SharedMapError.couldNotWrite
        }
        let lossless = try WebPEncoder().encode(image, config: .losslessPreset(level: 1))
        guard lossless.count > Self.maxLosslessBytes else { return lossless }
        return try WebPEncoder().encode(image, config: .preset(.photo, quality: 90.0))
    }

    private func add(
        _ data: Data, as path: String, method: CompressionMethod = .none, to archive: Archive
    ) throws {
        try archive.addEntry(
            with: path, type: .file, uncompressedSize: Int64(data.count), compressionMethod: method
        ) { position, size in
            let start = data.startIndex + Int(position)
            return data.subdata(in: start..<min(start + size, data.endIndex))
        }
    }
}
