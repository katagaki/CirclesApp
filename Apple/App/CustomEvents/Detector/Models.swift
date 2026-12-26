import CoreGraphics
import Foundation

public enum DetectionMode: String, CaseIterable, Identifiable, Sendable {
    case auto = "Auto"
    case vectorPDF = "Vector PDF"
    case raster = "Raster"

    public var id: String { rawValue }
}

public enum MapKind: String, CaseIterable, Identifiable, Sendable {
    case doujin
    case general

    public var id: String { rawValue }
}

public enum ABConvention: String, CaseIterable, Identifiable, Sendable {
    case comitia = "COMITIA (a right, b left)"
    case reversed = "Reversed (a left, b right)"

    public var id: String { rawValue }
}

public struct DetectionConfig: Sendable, Equatable {
    public var mode: DetectionMode = .auto
    public var pageIndex: Int = 0
    public var darkThreshold: Int = 155
    public var pdfRenderScale: CGFloat = 2.0
    public var minCellPixels: CGFloat = 10
    public var maxCellPixels: CGFloat = 120
    public var sizeToleranceRatio: CGFloat = 0.28
    public var maxSizeClusters: Int = 1
    public var chainCollinearIslands: Bool = true
    public var useVisionOCR: Bool = true
    public var abConvention: ABConvention = .comitia

    public init() {}
}

public enum TextSource: String, Sendable {
    case pdfText
    case visionOCR
    case mlClassifier
}

public struct TextObservation: Identifiable, Sendable {
    public let id = UUID()
    public let text: String
    public let rect: CGRect
    public let source: TextSource
    public let confidence: Float

    public init(text: String, rect: CGRect, source: TextSource, confidence: Float) {
        self.text = text
        self.rect = rect
        self.source = source
        self.confidence = confidence
    }
}

public enum SpaceLayoutType: Int, Sendable {
    case unknown = 0
    case aOnLeft = 1
    case aOnBottom = 2
    case aOnRight = 3
    case aOnTop = 4

    public var label: String {
        switch self {
        case .aOnLeft: "a←"
        case .aOnBottom: "a↓"
        case .aOnRight: "a→"
        case .aOnTop: "a↑"
        case .unknown: "?"
        }
    }
}

public enum NumberingConfidence: String, Sendable {
    case verified
    case inferred
    case unnumbered
}

public struct DetectedCell: Identifiable, Sendable {
    public let id: Int
    public let rect: CGRect
    public var islandID: Int = -1
    public var blockName: String?
    public var spaceNumber: Int?
    public var name: String?
    public var isChecked: Bool = false
    public var isUncertain: Bool = false
    public var layout: SpaceLayoutType = .unknown
    public var confidence: NumberingConfidence = .unnumbered

    public var center: CGPoint {
        CGPoint(x: rect.midX, y: rect.midY)
    }

    public var displayCode: String? {
        guard let blockName, let spaceNumber else { return nil }
        return String(format: "%@%02d", blockName, spaceNumber)
    }

    public init(id: Int, rect: CGRect) {
        self.id = id
        self.rect = rect
    }
}

public enum IslandOrientation: String, Sendable {
    case vertical
    case horizontal
    case single
}

public struct DetectedIsland: Identifiable, Sendable {
    public let id: Int
    public var cellIDs: [Int]
    public var bounds: CGRect
    public var orientation: IslandOrientation
    public var blockName: String?
    public var anchorCount: Int = 0
    public var confidence: NumberingConfidence = .unnumbered
}

public struct DetectionResult: Sendable {
    public let sourceName: String
    public let modeUsed: DetectionMode
    public let pageIndex: Int
    public let pageCount: Int
    public let imageWidth: Int
    public let imageHeight: Int
    public let modalCellSize: CGSize
    public var cells: [DetectedCell]
    public var islands: [DetectedIsland]
    public let textObservations: [TextObservation]
    public let diagnostics: [String]
    public let elapsedMs: Double
    public var kind: MapKind = .doujin
}
