//
//  OnHandPayload.swift
//  CiRCLES
//
//  Shared between the iOS app and the OnHand watch app. Keep this file free of
//  framework dependencies so both targets can compile it directly.
//

import Foundation

enum OnHandMessage {
    static let payload = "OnHand.Payload"
    static let guide = "OnHand.Guide"
    static let intent = "OnHand.Intent"
    static let assets = "OnHand.Assets"
    static let assetsVersion = "OnHand.AssetsVersion"
}

struct OnHandPayload: Codable, Sendable, Equatable {
    var eventNumber: Int
    var eventName: String
    var generatedAt: Date
    var days: [OnHandDay]
    var favorites: [OnHandFavorite]
    var isCustomEvent: Bool = false
    var guide: OnHandGuide? = nil

    static let empty = OnHandPayload(
        eventNumber: 0,
        eventName: "",
        generatedAt: .distantPast,
        days: [],
        favorites: [],
        isCustomEvent: false,
        guide: nil
    )

    enum CodingKeys: String, CodingKey {
        case eventNumber, eventName, generatedAt, days, favorites, isCustomEvent, guide
    }

    init(
        eventNumber: Int,
        eventName: String,
        generatedAt: Date,
        days: [OnHandDay],
        favorites: [OnHandFavorite],
        isCustomEvent: Bool = false,
        guide: OnHandGuide? = nil
    ) {
        self.eventNumber = eventNumber
        self.eventName = eventName
        self.generatedAt = generatedAt
        self.days = days
        self.favorites = favorites
        self.isCustomEvent = isCustomEvent
        self.guide = guide
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        eventNumber = try container.decode(Int.self, forKey: .eventNumber)
        eventName = try container.decode(String.self, forKey: .eventName)
        generatedAt = try container.decode(Date.self, forKey: .generatedAt)
        days = try container.decode([OnHandDay].self, forKey: .days)
        favorites = try container.decode([OnHandFavorite].self, forKey: .favorites)
        isCustomEvent = try container.decodeIfPresent(Bool.self, forKey: .isCustomEvent) ?? false
        guide = try container.decodeIfPresent(OnHandGuide.self, forKey: .guide)
    }
}

struct OnHandDay: Codable, Sendable, Equatable, Identifiable, Hashable {
    var id: Int
    var month: Int
    var day: Int
    var label: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, month, day, label
    }

    init(id: Int, month: Int, day: Int, label: String? = nil) {
        self.id = id
        self.month = month
        self.day = day
        self.label = label
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        month = try container.decode(Int.self, forKey: .month)
        day = try container.decode(Int.self, forKey: .day)
        label = try container.decodeIfPresent(String.self, forKey: .label)
    }
}

struct OnHandFavorite: Codable, Sendable, Equatable, Identifiable, Hashable {
    var id: Int
    var webCatalogID: Int
    var circleName: String
    var spaceLabel: String
    var hallName: String
    var hallFilename: String
    var mapKey: String
    var mapRect: OnHandRect?
    var day: Int
    var colorValue: Int
    var isVisited: Bool
    var items: [OnHandBuyItem]
}

struct OnHandRect: Codable, Sendable, Equatable, Hashable {
    var originX: Double
    var originY: Double
    var width: Double
    var height: Double

    var midX: Double { originX + width / 2.0 }
    var midY: Double { originY + height / 2.0 }
}

struct OnHandPoint: Codable, Sendable, Equatable, Hashable {
    var x: Double
    var y: Double
}

struct OnHandGuide: Codable, Sendable, Equatable, Hashable {
    var hallName: String
    var mapKey: String
    var instruction: String
    var symbolName: String
    var stopSpace: String
    var stopName: String
    var circleID: Int
    var buysEntryID: Int
    var isCorporate: Bool
    var colorValue: Int
    var stepIndex: Int
    var stepCount: Int
    var stopNumber: Int
    var stopCount: Int
    var isArriving: Bool
    var canReportBlocked: Bool
    var isPlanning: Bool
    var isTrapped: Bool
    var isFinished: Bool
    var stopRect: OnHandRect?
    var stepPath: [OnHandPoint]
    var items: [OnHandBuyItem]
}

struct OnHandGuideUpdate: Codable, Sendable, Equatable {
    var guide: OnHandGuide?
}

struct OnHandBuyItem: Codable, Sendable, Equatable, Identifiable, Hashable {
    var id: String
    var name: String
    var cost: Int
    var statusValue: Int
}

struct OnHandAssetBundle: Codable, Sendable {
    var version: String
    var circleCuts: [String: Data]
    var maps: [String: Data]

    static func decode(from data: Data) -> OnHandAssetBundle? {
        try? PropertyListDecoder().decode(OnHandAssetBundle.self, from: data)
    }

    func encoded() -> Data? {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try? encoder.encode(self)
    }
}

struct OnHandIntent: Codable, Sendable, Equatable {
    enum Kind: String, Codable, Sendable {
        case toggleVisited
        case cycleBuyItem
        case guideNext
        case guidePrevious
        case guideMarkVisited
        case guideReportBlocked
        case guideEnd
    }

    var kind: Kind
    var circleID: Int
    var itemID: String?
}
