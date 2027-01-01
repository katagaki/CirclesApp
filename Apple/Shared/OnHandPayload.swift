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
    var guide: OnHandGuide? = nil

    static let empty = OnHandPayload(
        eventNumber: 0,
        eventName: "",
        generatedAt: .distantPast,
        days: [],
        favorites: [],
        guide: nil
    )
}

struct OnHandDay: Codable, Sendable, Equatable, Identifiable, Hashable {
    var id: Int
    var month: Int
    var day: Int
    var label: String? = nil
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
    var isVisited: Bool = false
    var canReportBlocked: Bool
    var isPlanning: Bool
    var isTrapped: Bool
    var isFinished: Bool
    var canCircleBack: Bool
    var canGoBack: Bool
    var stopRect: OnHandRect?
    var stepPath: [OnHandPoint]
    var legPath: [OnHandPoint] = []
    var currentPoint: OnHandPoint? = nil
    var items: [OnHandBuyItem]
}

extension OnHandGuide {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        hallName = try container.decode(String.self, forKey: .hallName)
        mapKey = try container.decode(String.self, forKey: .mapKey)
        instruction = try container.decode(String.self, forKey: .instruction)
        symbolName = try container.decode(String.self, forKey: .symbolName)
        stopSpace = try container.decode(String.self, forKey: .stopSpace)
        stopName = try container.decode(String.self, forKey: .stopName)
        circleID = try container.decode(Int.self, forKey: .circleID)
        buysEntryID = try container.decode(Int.self, forKey: .buysEntryID)
        isCorporate = try container.decode(Bool.self, forKey: .isCorporate)
        colorValue = try container.decode(Int.self, forKey: .colorValue)
        stepIndex = try container.decode(Int.self, forKey: .stepIndex)
        stepCount = try container.decode(Int.self, forKey: .stepCount)
        stopNumber = try container.decode(Int.self, forKey: .stopNumber)
        stopCount = try container.decode(Int.self, forKey: .stopCount)
        isArriving = try container.decode(Bool.self, forKey: .isArriving)
        isVisited = try container.decodeIfPresent(Bool.self, forKey: .isVisited) ?? false
        canReportBlocked = try container.decode(Bool.self, forKey: .canReportBlocked)
        isPlanning = try container.decode(Bool.self, forKey: .isPlanning)
        isTrapped = try container.decode(Bool.self, forKey: .isTrapped)
        isFinished = try container.decode(Bool.self, forKey: .isFinished)
        canCircleBack = try container.decodeIfPresent(Bool.self, forKey: .canCircleBack) ?? false
        canGoBack = try container.decodeIfPresent(Bool.self, forKey: .canGoBack) ?? (stepIndex > 0 || isFinished)
        stopRect = try container.decodeIfPresent(OnHandRect.self, forKey: .stopRect)
        stepPath = try container.decodeIfPresent([OnHandPoint].self, forKey: .stepPath) ?? []
        legPath = try container.decodeIfPresent([OnHandPoint].self, forKey: .legPath) ?? []
        currentPoint = try container.decodeIfPresent(OnHandPoint.self, forKey: .currentPoint)
        items = try container.decodeIfPresent([OnHandBuyItem].self, forKey: .items) ?? []
    }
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
        case guideSkip
        case guideCircleBack
        case guidePrevious
        case guideMarkVisited
        case guideReportBlocked
        case guideEnd
    }

    var kind: Kind
    var circleID: Int
    var itemID: String?
}
