import AXiS
import CoreGraphics
import Foundation
import SQLite
import UIKit

enum CustomEventDatabaseBuilder {

    struct NormalizedMapAsset: Sendable {
        let pngData: Data
        let width: Int
        let height: Int
        let spaceSize: Int
        let spaces: [CustomMapSpace]
    }

    /// Normalizes an imported map image and its detected cells toward Comiket's 40px tile grid,
    /// capping the output dimension so maps stay sharp without blowing up memory.
    nonisolated static func normalizeMap(
        cgImage: CGImage,
        result: DetectionResult,
        startingBlockID: Int
    ) -> (asset: NormalizedMapAsset, nextBlockID: Int)? {
        let srcW = CGFloat(cgImage.width)
        let srcH = CGFloat(cgImage.height)
        guard srcW > 0, srcH > 0 else { return nil }

        let modalSide: CGFloat
        if result.modalCellSize.width > 0 && result.modalCellSize.height > 0 {
            modalSide = (result.modalCellSize.width + result.modalCellSize.height) * 0.5
        } else {
            modalSide = 40.0
        }

        let targetCell: CGFloat = 40.0
        let maxOutputSide: CGFloat = 3600.0
        var scale = targetCell / max(modalSide, 8.0)
        scale = min(scale, 3.0)
        scale = max(scale, 0.5)
        let maxSrcSide = max(srcW, srcH)
        if maxSrcSide * scale > maxOutputSide {
            scale = maxOutputSide / maxSrcSide
        }

        let outW = max(1, Int((srcW * scale).rounded()))
        let outH = max(1, Int((srcH * scale).rounded()))
        let spaceSize = max(12, Int((modalSide * scale).rounded()))

        guard let pngData = renderOpaquePNG(cgImage: cgImage, width: outW, height: outH) else {
            return nil
        }

        var blockNameToID: [String: Int] = [:]
        var nextBlockID = startingBlockID
        var usedKeys = Set<String>()
        var spaces: [CustomMapSpace] = []

        var fallbackCounter = 1
        var numberedCounters: [String: Int] = [:]

        let sortedCells = result.cells.sorted { lhs, rhs in
            if abs(lhs.rect.minY - rhs.rect.minY) > modalSide * 0.5 {
                return lhs.rect.minY < rhs.rect.minY
            }
            return lhs.rect.minX < rhs.rect.minX
        }

        for cell in sortedCells {
            let blockName: String
            if let detected = cell.blockName?.trimmingCharacters(in: .whitespacesAndNewlines), !detected.isEmpty {
                blockName = detected
            } else {
                blockName = "?"
            }

            let blockID: Int
            if let existing = blockNameToID[blockName] {
                blockID = existing
            } else {
                blockID = nextBlockID
                blockNameToID[blockName] = blockID
                nextBlockID += 1
            }

            var spaceNumber: Int
            if let detected = cell.spaceNumber, detected > 0 {
                spaceNumber = detected
            } else if blockName == "?" {
                spaceNumber = fallbackCounter
                fallbackCounter += 1
            } else {
                let nextNum = (numberedCounters[blockName] ?? 900) + 1
                numberedCounters[blockName] = nextNum
                spaceNumber = nextNum
            }

            while usedKeys.contains("\(blockID)-\(spaceNumber)") {
                spaceNumber += 1
            }
            usedKeys.insert("\(blockID)-\(spaceNumber)")

            let x = Int((cell.rect.minX * scale).rounded())
            let y = Int((cell.rect.minY * scale).rounded())
            let w = max(6, Int((cell.rect.width * scale).rounded()))
            let h = max(6, Int((cell.rect.height * scale).rounded()))
            let layoutRaw = cell.layout.rawValue > 0 ? cell.layout.rawValue : ComiketLayout.LayoutType.aOnLeft.rawValue

            spaces.append(
                CustomMapSpace(
                    blockID: blockID,
                    blockName: blockName,
                    spaceNumber: spaceNumber,
                    x: x,
                    y: y,
                    width: w,
                    height: h,
                    layoutTypeRaw: layoutRaw
                )
            )
        }

        let asset = NormalizedMapAsset(
            pngData: pngData,
            width: outW,
            height: outH,
            spaceSize: spaceSize,
            spaces: spaces
        )
        return (asset, nextBlockID)
    }

    nonisolated private static func renderOpaquePNG(cgImage: CGImage, width: Int, height: Int) -> Data? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.interpolationQuality = .high
        ctx.setFillColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let rendered = ctx.makeImage() else { return nil }
        return UIImage(cgImage: rendered).pngData()
    }

    nonisolated static func writeTextDatabase(
        event: CustomEvent,
        to url: URL
    ) throws {
        let tempURL = url.deletingLastPathComponent().appending(path: ".\(url.lastPathComponent).tmp")
        try? FileManager.default.removeItem(at: tempURL)

        let db = try Connection(tempURL.path(percentEncoded: false))
        try db.execute("""
            CREATE TABLE ComiketInfoWC (
                comiketNo INTEGER PRIMARY KEY,
                comiketName TEXT,
                cutSizeW INTEGER, cutSizeH INTEGER,
                cutOriginX INTEGER, cutOriginY INTEGER,
                cutOffsetX INTEGER, cutOffsetY INTEGER,
                mapSizeW INTEGER, mapSizeH INTEGER,
                mapOriginX INTEGER, mapOriginY INTEGER,
                map2SizeW INTEGER, map2SizeH INTEGER,
                map2OriginX INTEGER, map2OriginY INTEGER
            );
            CREATE TABLE ComiketDateWC (
                comiketNo INTEGER,
                id INTEGER PRIMARY KEY,
                year INTEGER, month INTEGER, day INTEGER
            );
            CREATE TABLE ComiketMapWC (
                comiketNo INTEGER,
                id INTEGER PRIMARY KEY,
                name TEXT,
                filename TEXT,
                x INTEGER, y INTEGER, w INTEGER, h INTEGER,
                allFilename TEXT,
                x2 INTEGER, y2 INTEGER, w2 INTEGER, h2 INTEGER,
                rotate INTEGER
            );
            CREATE TABLE ComiketAreaWC (
                comiketNo INTEGER,
                id INTEGER PRIMARY KEY,
                name TEXT,
                simpleName TEXT,
                mapId INTEGER,
                x INTEGER, y INTEGER, w INTEGER, h INTEGER,
                x2 INTEGER, y2 INTEGER, w2 INTEGER, h2 INTEGER,
                allFilename TEXT
            );
            CREATE TABLE ComiketBlockWC (
                comiketNo INTEGER,
                id INTEGER PRIMARY KEY,
                name TEXT,
                areaId INTEGER
            );
            CREATE TABLE ComiketMappingWC (
                comiketNo INTEGER,
                blockId INTEGER,
                mapId INTEGER
            );
            CREATE TABLE ComiketLayoutWC (
                comiketNo INTEGER,
                blockId INTEGER,
                spaceNo INTEGER,
                xpos INTEGER, ypos INTEGER,
                xpos2 INTEGER, ypos2 INTEGER,
                layout INTEGER,
                mapId INTEGER,
                hallId INTEGER
            );
            CREATE TABLE ComiketGenreWC (
                comiketNo INTEGER,
                id INTEGER PRIMARY KEY,
                name TEXT,
                code INTEGER,
                day INTEGER
            );
            CREATE TABLE ComiketCircleWC (
                comiketNo INTEGER,
                id INTEGER PRIMARY KEY,
                pageNo INTEGER, cutIndex INTEGER,
                day INTEGER, blockId INTEGER,
                spaceNo INTEGER, spaceNoSub INTEGER,
                genreId INTEGER,
                circleName TEXT, circleKana TEXT,
                penName TEXT, bookName TEXT,
                url TEXT, mailAddr TEXT,
                description TEXT, memo TEXT,
                updateId INTEGER, updateData TEXT,
                circlems TEXT, rss TEXT, updateFlag INTEGER
            );
            CREATE TABLE ComiketCircleExtend (
                comiketNo INTEGER,
                id INTEGER PRIMARY KEY,
                WCId INTEGER,
                twitterURL TEXT,
                pixivURL TEXT,
                CirclemsPortalURL TEXT
            );
            CREATE INDEX idx_layout_map ON ComiketLayoutWC(mapId);
            CREATE INDEX idx_circle_block_space_day ON ComiketCircleWC(blockId, spaceNo, day);
            CREATE INDEX idx_extend_wcid ON ComiketCircleExtend(WCId);
            CREATE INDEX idx_mapping_block ON ComiketMappingWC(blockId);
            CREATE INDEX idx_mapping_map ON ComiketMappingWC(mapId);
        """)

        let eventNo = event.eventNumber
        let firstMap = event.maps.first
        let mapW = firstMap?.imageWidth ?? 2000
        let mapH = firstMap?.imageHeight ?? 2000

        try db.transaction {
            try db.run(
                """
                INSERT INTO ComiketInfoWC VALUES (?, ?, 180, 256, 0, 0, 0, 0, ?, ?, 0, 0, ?, ?, 0, 0)
                """,
                eventNo, event.name, mapW, mapH, mapW, mapH
            )

            let calendar = Calendar(identifier: .gregorian)
            let days = event.days.isEmpty
                ? [CustomDay(id: 1, label: "Day 1", date: .now)]
                : event.days.sorted(by: { $0.id < $1.id })

            for day in days {
                let comps = calendar.dateComponents([.year, .month, .day], from: day.date)
                try db.run(
                    "INSERT INTO ComiketDateWC VALUES (?, ?, ?, ?, ?)",
                    eventNo, day.id, comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1
                )
            }

            var insertedBlocks = Set<Int>()
            for map in event.maps {
                try db.run(
                    "INSERT INTO ComiketMapWC VALUES (?, ?, ?, ?, 0, 0, ?, ?, '', 0, 0, ?, ?, 0)",
                    eventNo, map.id, map.hallName, map.filename,
                    map.imageWidth, map.imageHeight, map.imageWidth, map.imageHeight
                )
                try db.run(
                    "INSERT INTO ComiketAreaWC VALUES (?, ?, ?, ?, ?, 0, 0, ?, ?, 0, 0, ?, ?, '')",
                    eventNo, map.id, map.hallName, map.hallName, map.id,
                    map.imageWidth, map.imageHeight, map.imageWidth, map.imageHeight
                )

                var blocksInMap: [(Int, String)] = []
                for space in map.spaces {
                    if insertedBlocks.insert(space.blockID).inserted {
                        blocksInMap.append((space.blockID, space.blockName))
                    }
                    try db.run(
                        "INSERT INTO ComiketLayoutWC VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                        eventNo, space.blockID, space.spaceNumber,
                        space.x, space.y, space.x, space.y,
                        space.layoutTypeRaw, map.id, map.id
                    )
                }

                for (blockID, blockName) in blocksInMap {
                    try db.run(
                        "INSERT INTO ComiketBlockWC VALUES (?, ?, ?, ?)",
                        eventNo, blockID, blockName, map.id
                    )
                    try db.run(
                        "INSERT INTO ComiketMappingWC VALUES (?, ?, ?)",
                        eventNo, blockID, map.id
                    )
                }
            }

            for circle in event.circles {
                if insertedBlocks.insert(circle.blockID).inserted {
                    try db.run(
                        "INSERT INTO ComiketBlockWC VALUES (?, ?, ?, ?)",
                        eventNo, circle.blockID, circle.blockName, circle.mapID
                    )
                    try db.run(
                        "INSERT INTO ComiketMappingWC VALUES (?, ?, ?)",
                        eventNo, circle.blockID, circle.mapID
                    )
                }

                try db.run(
                    """
                    INSERT INTO ComiketCircleWC VALUES (
                        ?, ?, 0, 0, ?, ?, ?, ?, 0,
                        ?, '', ?, '', ?, '', ?, '', 0, '', '', '', 0
                    )
                    """,
                    eventNo, circle.id,
                    circle.dayID, circle.blockID,
                    circle.spaceNumber, circle.spaceNumberSuffix,
                    circle.circleName, circle.penName,
                    circle.urlString, circle.descriptionText
                )
                try db.run(
                    "INSERT INTO ComiketCircleExtend VALUES (?, ?, ?, ?, ?, '')",
                    eventNo, circle.id, circle.id,
                    circle.twitterURLString, circle.pixivURLString
                )
            }
        }

        try? FileManager.default.removeItem(at: url)
        try FileManager.default.moveItem(at: tempURL, to: url)
    }

    nonisolated static func writeImageDatabase(
        event: CustomEvent,
        mapImagesDirectory: URL,
        cutImagesDirectory: URL,
        to url: URL
    ) throws {
        let tempURL = url.deletingLastPathComponent().appending(path: ".\(url.lastPathComponent).tmp")
        try? FileManager.default.removeItem(at: tempURL)

        let db = try Connection(tempURL.path(percentEncoded: false))
        try db.execute("""
            CREATE TABLE ComiketCommonImage (
                name TEXT PRIMARY KEY,
                image BLOB
            );
            CREATE TABLE ComiketCircleImage (
                id INTEGER PRIMARY KEY,
                cutImage BLOB
            );
        """)

        let commonTable = Table("ComiketCommonImage")
        let colName = Expression<String>("name")
        let colImage = Expression<Data>("image")

        let circleTable = Table("ComiketCircleImage")
        let colID = Expression<Int>("id")
        let colCut = Expression<Data>("cutImage")

        try db.transaction {
            for map in event.maps {
                let fileURL = mapImagesDirectory.appending(path: "\(map.filename).png")
                if let data = try? Data(contentsOf: fileURL) {
                    try db.run(commonTable.insert(or: .replace, colName <- map.filename, colImage <- data))
                }
            }
            for circle in event.circles {
                if let cutName = circle.cutImageFilename {
                    let cutURL = cutImagesDirectory.appending(path: cutName)
                    if let data = try? Data(contentsOf: cutURL) {
                        try db.run(circleTable.insert(or: .replace, colID <- circle.id, colCut <- data))
                    }
                }
            }
        }

        try? FileManager.default.removeItem(at: url)
        try FileManager.default.moveItem(at: tempURL, to: url)
    }
}
