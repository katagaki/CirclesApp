import AXiS
import Foundation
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
    var x: Int
    var y: Int
    var width: Int?
    var height: Int?
    var layoutTypeRaw: Int

    var id: String { "\(blockID)-\(spaceNumber)" }

    var layoutType: ComiketLayout.LayoutType {
        ComiketLayout.LayoutType(rawValue: layoutTypeRaw) ?? .unknown
    }

    var displayName: String {
        "\(blockName)\(String(format: "%02d", spaceNumber))"
    }
}

struct CustomCircle: Codable, Identifiable, Hashable, Sendable {
    var id: Int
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

    var color: WebCatalogColor {
        WebCatalogColor(rawValue: colorRawValue) ?? .orange
    }

    var formattedSpaceName: String {
        let suffix: String = switch spaceNumberSuffix {
        case 0: "a"
        case 1: "b"
        case 2: "c"
        default: ""
        }
        return "\(blockName)\(String(format: "%02d", spaceNumber))\(suffix)"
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
