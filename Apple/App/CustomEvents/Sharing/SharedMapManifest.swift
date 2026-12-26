import Foundation

/// `manifest.json` inside a `.circlesmap` file. Android reads it too, so keep the keys platform-neutral.
struct SharedMapManifest: Codable, Sendable {

    static let currentVersion = 1

    struct Day: Codable, Sendable {
        var id: Int
        var label: String
        var date: String
    }

    struct Map: Codable, Sendable {
        var id: Int
        var dayID: Int
        var name: String
        var image: String
        var width: Int
        var height: Int
        var spaceSize: Int
        var supportsSubspaces: Bool
        var spaces: [Space]
        var fingerprint: String?
    }

    struct Space: Codable, Sendable {
        var blockID: Int
        var block: String
        var number: Int
        var name: String?
        var x: Int
        var y: Int
        var width: Int?
        var height: Int?
        var layout: Int
    }

    struct Circle: Codable, Sendable {
        var id: Int
        var dayID: Int
        var mapID: Int
        var blockID: Int
        var block: String
        var number: Int
        var suffix: Int
        var name: String
        var penName: String
        var description: String
        var url: String
        var twitterURL: String
        var pixivURL: String
        var cut: String?
    }

    var version: Int
    var id: UUID
    var revision: Int
    var name: String
    var days: [Day]
    var maps: [Map]
    var circles: [Circle]
    var eventDate: String?
    var source: String?
}

extension SharedMapManifest {

    init(event: CustomEvent, includesCircles: Bool) {
        self.init(
            version: Self.currentVersion,
            id: event.shareID ?? event.id,
            revision: event.revision ?? 1,
            name: event.name,
            days: event.days.map { Day(id: $0.id, label: $0.label, date: Self.dayFormat.format($0.date)) },
            maps: event.maps.map(Map.init),
            circles: includesCircles ? event.circles.map(Circle.init) : []
        )
    }

    static var dayFormat: Date.ISO8601FormatStyle {
        Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
    }
}

extension SharedMapManifest.Map {

    init(_ map: CustomMap) {
        self.init(
            id: map.id, dayID: map.dayID, name: map.hallName, image: "maps/\(map.id).webp",
            width: map.imageWidth, height: map.imageHeight, spaceSize: map.spaceSize,
            supportsSubspaces: map.supportsSubspaces,
            spaces: map.spaces.map {
                SharedMapManifest.Space(
                    blockID: $0.blockID, block: $0.blockName, number: $0.spaceNumber, name: $0.name,
                    x: $0.x, y: $0.y, width: $0.width, height: $0.height, layout: $0.layoutTypeRaw
                )
            }
        )
    }
}

extension SharedMapManifest.Circle {

    init(_ circle: CustomCircle) {
        self.init(
            id: circle.id, dayID: circle.dayID, mapID: circle.mapID, blockID: circle.blockID,
            block: circle.blockName, number: circle.spaceNumber, suffix: circle.spaceNumberSuffix,
            name: circle.circleName, penName: circle.penName, description: circle.descriptionText,
            url: circle.urlString, twitterURL: circle.twitterURLString, pixivURL: circle.pixivURLString,
            cut: circle.cutImageFilename == nil ? nil : "cuts/\(circle.id).jpg"
        )
    }
}
