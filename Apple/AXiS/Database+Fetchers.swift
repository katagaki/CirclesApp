import SQLite
import UIKit

extension Database {
    // MARK: Text Data

    public func circles(_ identifiers: [Int], reversed: Bool = false) -> [ComiketCircle] {
        guard let textDatabase = getTextDatabase() else { return [] }
        return Self.circles(identifiers, reversed: reversed, from: textDatabase)
    }

    public nonisolated static func circles(
        _ identifiers: [Int],
        reversed: Bool = false,
        from textDatabase: Connection
    ) -> [ComiketCircle] {
        guard !identifiers.isEmpty else { return [] }
        do {
            let circlesTable = Table("ComiketCircleWC")
            let circleExtendedInformationTable = Table("ComiketCircleExtend")
            let id = Expression<Int>("id")

            let joinedTable = circlesTable.join(
                .leftOuter,
                circleExtendedInformationTable,
                on: circlesTable[id] == circleExtendedInformationTable[id]
            )

            let query = joinedTable
                .filter(identifiers.contains(circlesTable[id]))
                .order(reversed ? circlesTable[id].desc : circlesTable[id].asc)
            let circles = try textDatabase.prepare(query).map { row in
                let circle = ComiketCircle(from: row)
                let extendedInformation = ComiketCircleExtendedInformation(from: row)
                circle.extendedInformation = extendedInformation
                return circle
            }

            let blockIDs = Set(circles.map { $0.blockID })
            if !blockIDs.isEmpty {
                let blocksTable = Table("ComiketBlockWC")
                let blockIDCol = Expression<Int>("id")

                let blockQuery = blocksTable.filter(blockIDs.contains(blockIDCol))
                let blocks = try textDatabase.prepare(blockQuery).map { ComiketBlock(from: $0) }
                let blockDict = Dictionary(uniqueKeysWithValues: blocks.map { ($0.id, $0) })

                for circle in circles {
                    circle.block = blockDict[circle.blockID]
                }
            }

            return circles
        } catch {
            debugPrint(error.localizedDescription)
        }
        return []
    }

    public func genres() -> [ComiketGenre] {
        if let cachedGenres { return cachedGenres }
        guard let textDatabase = getTextDatabase() else { return [] }
        let result = Self.readGenres(from: textDatabase)
        cachedGenres = result
        return result
    }

    public func blocks() -> [ComiketBlock] {
        if let cachedBlocks { return cachedBlocks }
        guard let textDatabase = getTextDatabase() else { return [] }
        let result = Self.readBlocks(from: textDatabase)
        cachedBlocks = result
        return result
    }

    public func dates() -> [ComiketDate] {
        if let cachedDates { return cachedDates }
        guard let textDatabase = getTextDatabase() else { return [] }
        let result = Self.readDates(from: textDatabase)
        cachedDates = result
        return result
    }

    public func maps() -> [ComiketMap] {
        if let cachedMaps { return cachedMaps }
        guard let textDatabase = getTextDatabase() else { return [] }
        let result = Self.readMaps(from: textDatabase)
        cachedMaps = result
        return result
    }

    nonisolated static func readGenres(from textDatabase: Connection) -> [ComiketGenre] {
        do {
            let table = Table("ComiketGenreWC")
            return try textDatabase.prepare(table).map { ComiketGenre(from: $0) }
                .sorted(by: { $0.id < $1.id })
        } catch {
            debugPrint(error.localizedDescription)
            return []
        }
    }

    nonisolated static func readBlocks(from textDatabase: Connection) -> [ComiketBlock] {
        do {
            let table = Table("ComiketBlockWC")
            return try textDatabase.prepare(table).map { ComiketBlock(from: $0) }
                .sorted(by: { $0.id < $1.id })
        } catch {
            debugPrint(error.localizedDescription)
            return []
        }
    }

    nonisolated static func readDates(from textDatabase: Connection) -> [ComiketDate] {
        do {
            let table = Table("ComiketDateWC")
            return try textDatabase.prepare(table).map { ComiketDate(from: $0) }
                .sorted(by: { $0.id < $1.id })
        } catch {
            debugPrint(error.localizedDescription)
            return []
        }
    }

    nonisolated static func readMaps(from textDatabase: Connection) -> [ComiketMap] {
        do {
            let table = Table("ComiketMapWC")
            return try textDatabase.prepare(table).map { ComiketMap(from: $0) }
                .sorted(by: { $0.id < $1.id })
        } catch {
            debugPrint(error.localizedDescription)
            return []
        }
    }

    public func events() -> [ComiketEvent] {
        if let textDatabase = getTextDatabase() {
            do {
                let table = Table("ComiketInfoWC")
                return try textDatabase.prepare(table).map { ComiketEvent(from: $0) }
                    .sorted(by: { $0.eventNumber < $1.eventNumber })
            } catch {
                debugPrint(error.localizedDescription)
            }
        }
        return []
    }

    // MARK: Images

    public func coverImage() -> UIImage? { commonImage(named: "0001") }
    public func blockImage(_ blockID: Int) -> UIImage? { commonImage(named: "B\(blockID)") }
    public func jikoCircleCutImage() -> UIImage? { commonImage(named: "JIKO") }

    public func mapImage(for hall: ComiketHall, on day: Int, usingHighDefinition: Bool) -> UIImage? {
        return commonImage(named: "\(usingHighDefinition ? "LWMP" : "WMP")\(day)\(hall.rawValue)")
    }

    public func genreImage(for hall: ComiketHall, on day: Int, usingHighDefinition: Bool) -> UIImage? {
        return commonImage(named: "\(usingHighDefinition ? "LWGR" : "WGR")\(day)\(hall.rawValue)")
    }

    public func mapImageAsync(for hall: ComiketHall, on day: Int, usingHighDefinition: Bool) async -> UIImage? {
        await commonImageAsync(named: "\(usingHighDefinition ? "LWMP" : "WMP")\(day)\(hall.rawValue)")
    }

    public func mapImageAsync(named filename: String) async -> UIImage? {
        await commonImageAsync(named: filename)
    }

    public func genreImageAsync(for hall: ComiketHall, on day: Int, usingHighDefinition: Bool) async -> UIImage? {
        await commonImageAsync(named: "\(usingHighDefinition ? "LWGR" : "WGR")\(day)\(hall.rawValue)")
    }

    public func cachedCircleImage(for id: Int) -> UIImage? {
        cachedDecodedImage("circle:\(id)")
    }

    public func circleImageAsync(for id: Int) async -> UIImage? {
        let key = "circle:\(id)"
        if let cachedImage = cachedDecodedImage(key) {
            return cachedImage
        }
        if !circleImageIDs.isEmpty && !circleImageIDs.contains(id) {
            return nil
        }
        guard let imageDatabase = getImageDatabase() else {
            return nil
        }
        let decoded = await Task.detached(priority: .userInitiated) {
            guard let data = Database.readCircleImageData(from: imageDatabase, id: id),
                  let image = UIImage(data: data) else {
                return nil as UIImage?
            }
            return image.preparingForDisplay() ?? image
        }.value
        guard let decoded else { return nil }
        cacheDecodedImage(decoded, key: key, cost: decodedCost(of: decoded))
        return decoded
    }

    public func commonImage(named imageName: String) -> UIImage? {
        let key = "common:\(imageName)"
        if let cachedImage = cachedDecodedImage(key) {
            return cachedImage
        }
        guard let imageDatabase = getImageDatabase(),
              let imageData = Database.readCommonImageData(from: imageDatabase, name: imageName),
              let image = UIImage(data: imageData) else {
            return nil
        }
        cacheDecodedImage(image, key: key, cost: decodedCost(of: image))
        return image
    }

    public func commonImageAsync(named imageName: String) async -> UIImage? {
        let key = "common:\(imageName)"
        if let cachedImage = cachedDecodedImage(key) {
            return cachedImage
        }
        guard let imageDatabase = getImageDatabase() else { return nil }
        let decoded = await Task.detached(priority: .userInitiated) {
            guard let data = Database.readCommonImageData(from: imageDatabase, name: imageName),
                  let image = UIImage(data: data) else {
                return nil as UIImage?
            }
            return image.preparingForDisplay() ?? image
        }.value
        guard let decoded else { return nil }
        cacheDecodedImage(decoded, key: key, cost: decodedCost(of: decoded))
        return decoded
    }

    func decodedCost(of image: UIImage) -> Int {
        if let cgImage = image.cgImage {
            return cgImage.bytesPerRow * cgImage.height
        }
        return Int(image.size.width * image.size.height * 4.0)
    }
}
