import CoreGraphics
import Foundation
import UIKit
import AXiS

@MainActor
enum OnHandAssetBuilder {

    static let mapOutputSize: CGFloat = 2000.0
    static let circleCutOutputSize: CGFloat = 220.0

    static func version(
        for payload: OnHandPayload,
        navigator: Navigator? = nil,
        customEventRevision: Int = 0
    ) -> String {
        let identifiers = payload.favorites.map { String($0.id) }.sorted().joined(separator: ",")
        let mapKeys = Set(payload.favorites.map(\.mapKey)).sorted().joined(separator: ",")
        var guideTag = ""
        if let guide = payload.guide {
            let stopIDs = (navigator?.route?.stops.map { String($0.circleID) } ?? [String(guide.circleID)])
                .sorted()
                .joined(separator: ",")
            guideTag = "|g:\(guide.isCorporate ? "c" : "d"):\(guide.mapKey):\(stopIDs)"
        }
        return "\(payload.eventNumber)-\(customEventRevision)-\(identifiers.hashValue)-\(mapKeys.hashValue)-\(guideTag.hashValue)"
    }

    static func build(
        payload: OnHandPayload,
        navigator: Navigator,
        database: Database,
        customEventRevision: Int = 0
    ) async -> OnHandAssetBundle? {
        let circles = payload.favorites.isEmpty ? [] : database.circles(payload.favorites.map { $0.id })

        var circleCuts = await circleCuts(for: circles, database: database)
        if let guide = payload.guide, guide.isCorporate {
            let stopIDs = Set((navigator.route?.stops.map(\.circleID) ?? []) + [guide.circleID])
            for boothID in stopIDs {
                guard !Task.isCancelled else { break }
                guard let image = await database.corporateCutImageAsync(for: boothID),
                      let data = jpegData(from: image, fittingWithin: circleCutOutputSize) else { continue }
                circleCuts["corp-\(boothID)"] = data
            }
        }

        var maps = await maps(for: payload, database: database)
        if let guide = payload.guide, !guide.mapKey.isEmpty, maps[guide.mapKey] == nil {
            let guideImage: UIImage?
            if guide.isCorporate, let area = navigator.activeCorporateArea {
                guideImage = await database.corporateMapImageAsync(forArea: area)
            } else if let hall = navigator.activeHall, let day = navigator.activeDay {
                guideImage = await database.mapImageAsync(for: hall, on: day, usingHighDefinition: true)
            } else if let filename = navigator.activeMapFilename {
                guideImage = await database.mapImageAsync(named: filename)
            } else {
                guideImage = nil
            }
            if let guideImage,
               let data = jpegData(from: guideImage, fittingWithin: mapOutputSize, quality: 0.75) {
                maps[guide.mapKey] = data
            }
        }

        guard !Task.isCancelled else { return nil }
        guard !circleCuts.isEmpty || !maps.isEmpty else { return nil }

        return OnHandAssetBundle(
            version: version(for: payload, navigator: navigator, customEventRevision: customEventRevision),
            circleCuts: circleCuts,
            maps: maps
        )
    }

    // MARK: Circle cuts

    private static func circleCuts(
        for circles: [ComiketCircle],
        database: Database
    ) async -> [String: Data] {
        var circleCuts: [String: Data] = [:]
        for circle in circles {
            guard !Task.isCancelled else { break }
            guard let image = await database.circleImageAsync(for: circle.id) else { continue }
            guard let data = jpegData(from: image, fittingWithin: circleCutOutputSize) else { continue }
            circleCuts[String(circle.id)] = data
        }
        return circleCuts
    }

    // MARK: Hall maps

    private static func maps(for payload: OnHandPayload, database: Database) async -> [String: Data] {
        var maps: [String: Data] = [:]
        let mapped = payload.favorites.filter { $0.mapRect != nil }
        for favorite in mapped where maps[favorite.mapKey] == nil {
            guard !Task.isCancelled else { break }
            guard !favorite.hallFilename.isEmpty else { continue }
            let image: UIImage?
            if let hall = ComiketHall(rawValue: favorite.hallFilename) {
                image = await database.mapImageAsync(
                    for: hall,
                    on: favorite.day,
                    usingHighDefinition: true
                )
            } else {
                image = await database.mapImageAsync(named: favorite.hallFilename)
            }
            guard let image else { continue }
            guard let data = jpegData(
                from: image,
                fittingWithin: mapOutputSize,
                quality: 0.75
            ) else { continue }
            maps[favorite.mapKey] = data
        }
        return maps
    }

    // MARK: Encoding

    private static func jpegData(
        from image: UIImage,
        fittingWithin maximumDimension: CGFloat,
        quality: CGFloat = 0.8
    ) -> Data? {
        let largestSide = max(image.size.width, image.size.height)
        guard largestSide > 0.0 else { return nil }
        let scale = min(1.0, maximumDimension / largestSide)
        let targetSize = CGSize(
            width: (image.size.width * scale).rounded(),
            height: (image.size.height * scale).rounded()
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let resized = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: targetSize))
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}
