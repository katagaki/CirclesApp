import Foundation
import UIKit

/// Writes the areas of an event for the gallery, without its images, circles or notes.
struct GalleryMapWriter: Sendable {

    let event: CustomEvent
    let mapImagesDirectory: URL

    @concurrent
    func write(source: URL, eventDate: Date) async throws -> Data {
        var manifest = SharedMapManifest(event: event, includesCircles: false)
        manifest.source = source.absoluteString
        manifest.eventDate = SharedMapManifest.dayFormat.format(eventDate)
        var maps: [SharedMapManifest.Map] = []
        for (map, var entry) in zip(event.maps, manifest.maps) where !map.spaces.isEmpty {
            try Task.checkCancellation()
            let url = mapImagesDirectory.appending(path: "\(map.filename).png")
            guard let image = UIImage(contentsOfFile: url.path(percentEncoded: false))?.cgImage,
                  let fingerprint = MapFingerprint(image) else { throw SharedMapError.couldNotWrite }
            entry.image = ""
            entry.fingerprint = fingerprint.encoded
            maps.append(entry)
        }
        manifest.maps = maps
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(manifest)
    }
}
