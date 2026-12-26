import AXiS
import Foundation
import ORBiT
import RADiUS

struct CustomEvent: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var eventNumber: Int
    var name: String
    var days: [CustomDay]
    var maps: [CustomMap]
    var circles: [CustomCircle]
    var nextMapID: Int
    var nextBlockID: Int
    var nextCircleID: Int
    var shareID: UUID?
    var revision: Int?
    var importedRevision: Int?
    var sharedLink: CustomEventLink?
    var galleryEntry: CustomEventGalleryEntry?

    init(
        id: UUID = UUID(),
        eventNumber: Int,
        name: String,
        days: [CustomDay] = [],
        maps: [CustomMap] = [],
        circles: [CustomCircle] = [],
        nextMapID: Int = 1,
        nextBlockID: Int = 1,
        nextCircleID: Int = 1
    ) {
        self.id = id
        self.eventNumber = eventNumber
        self.name = name
        self.days = days
        self.maps = maps
        self.circles = circles
        self.nextMapID = nextMapID
        self.nextBlockID = nextBlockID
        self.nextCircleID = nextCircleID
        self.shareID = id
        self.revision = 1
    }

    var isPublished: Bool {
        sharedLink?.isExpired == false || galleryEntry != nil
    }

    mutating func advanceNextIDs() {
        nextMapID = max(nextMapID, (maps.map(\.id).max() ?? 0) + 1)
        nextCircleID = max(nextCircleID, (circles.map(\.id).max() ?? 0) + 1)
        let blockIDs = maps.flatMap { $0.spaces.map(\.blockID) } + circles.map(\.blockID)
        nextBlockID = max(nextBlockID, (blockIDs.max() ?? 0) + 1)
    }
}

struct CustomDay: Codable, Identifiable, Hashable, Sendable {
    var id: Int
    var label: String
    var date: Date
}

struct CustomMap: Codable, Identifiable, Hashable, Sendable {
    var id: Int
    var dayID: Int
    var hallName: String
    var filename: String
    var imageWidth: Int
    var imageHeight: Int
    var spaceSize: Int
    var supportsSubspaces: Bool
    var spaces: [CustomMapSpace]
}

struct CustomMapSpace: Codable, Identifiable, Hashable, Sendable {
    var blockID: Int
    var blockName: String
    var spaceNumber: Int
    var name: String?
    var x: Int
    var y: Int
    var width: Int?
    var height: Int?
    var layoutTypeRaw: Int

    var id: String { "\(blockID)-\(spaceNumber)" }

    var layoutType: ComiketLayout.LayoutType {
        ComiketLayout.LayoutType(rawValue: layoutTypeRaw) ?? .unknown
    }

    func rect(defaultSize: Int) -> CGRect {
        CGRect(x: x, y: y, width: width ?? defaultSize, height: height ?? defaultSize)
    }

    var displayName: String {
        MapArea.code(block: blockName, number: spaceNumber)
    }

    var subtitle: String? {
        name == displayName ? nil : name
    }
}

struct CustomCircle: Codable, Identifiable, Hashable, Sendable {
    var id: Int
    /// The circle's ID in the shared map it was imported from.
    var sourceID: Int?
    var dayID: Int
    var mapID: Int
    var blockID: Int
    var blockName: String
    var spaceNumber: Int
    var spaceNumberSuffix: Int
    var circleName: String
    var penName: String
    var descriptionText: String
    var memo: String
    var colorRawValue: Int
    var cutImageFilename: String?
    var urlString: String
    var twitterURLString: String
    var pixivURLString: String

    static let defaultColor = WebCatalogColor.orange

    var color: WebCatalogColor {
        WebCatalogColor(rawValue: colorRawValue) ?? Self.defaultColor
    }

    var formattedSpaceName: String {
        let suffix: String = switch spaceNumberSuffix {
        case 0: "a"
        case 1: "b"
        case 2: "c"
        default: ""
        }
        return "\(MapArea.code(block: blockName, number: spaceNumber))\(suffix)"
    }
}

struct CustomSpaceSelection: Identifiable, Hashable, Sendable {
    var eventID: UUID
    var mapID: Int
    var dayID: Int
    var blockID: Int
    var blockName: String
    var spaceNumber: Int
    var spaceNumberSuffix: Int = -1

    var id: String { "\(eventID.uuidString)-\(mapID)-\(blockID)-\(spaceNumber)" }
}

struct MapEditRequest: Identifiable, Sendable {
    let eventID: UUID
    let mapID: Int

    var id: String { "\(eventID.uuidString)-\(mapID)" }
}

enum MapImportPickerType: Sendable {
    case file
    case photos
}

enum MapImportSource: Identifiable, Sendable {
    case file(URL)
    case images([Data])

    var id: String {
        switch self {
        case .file(let url): "file:\(url.path(percentEncoded: false))"
        case .images(let data): "images:\(data.count):\(data.first?.count ?? 0)"
        }
    }
}

struct SharedMapImportRequest: Identifiable, Sendable {
    enum Source: Sendable {
        case file(URL)
        case link(MapLinkAddress)
        case gallery(id: String)
    }

    let id = UUID()
    let source: Source
}

struct AddCircleRequest: Identifiable, Equatable, Sendable {
    let id: UUID = UUID()
    var preselectedSpace: CustomSpaceSelection?
    var editingCircle: CustomCircle?
    var importedText: String?

    init(
        preselectedSpace: CustomSpaceSelection? = nil,
        editingCircle: CustomCircle? = nil,
        importedText: String? = nil
    ) {
        self.preselectedSpace = preselectedSpace
        self.editingCircle = editingCircle
        self.importedText = importedText
    }
}
