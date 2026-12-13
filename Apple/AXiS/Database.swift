import Foundation
import RADiUS
import SQLite

import UIKit

@Observable
@MainActor
public class Database {

    @ObservationIgnored public var databaseInformation: WebCatalogDatabase?
    @ObservationIgnored public var textDatabase: Connection?
    @ObservationIgnored public var imageDatabase: Connection?
    @ObservationIgnored public var textDatabaseURL: URL?
    @ObservationIgnored public var imageDatabaseURL: URL?
    @ObservationIgnored public var corporateDatabase: Connection?
    @ObservationIgnored public var corporateDatabaseURL: URL?
    @ObservationIgnored public var commonImageNames: Set<String> = []
    @ObservationIgnored public var circleImageIDs: Set<Int> = []
    @ObservationIgnored var cachedDates: [ComiketDate]?
    @ObservationIgnored var cachedMaps: [ComiketMap]?
    @ObservationIgnored var cachedBlocks: [ComiketBlock]?
    @ObservationIgnored var cachedGenres: [ComiketGenre]?
    @ObservationIgnored private let decodedImageCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    public var commonImagesLoadCount: Int = 0
    public var circleImagesLoadCount: Int = 0
    public var corporateLoadCount: Int = 0

    public let dataStoreURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    public static let groupContainerURL = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: "group.com.tsubuzaki.CiRCLES"
    )

    public init() {
    }

    static let indexedFlagKeyPrefix = "Database.Indexed."
    static let stagingDirectoryPrefix = ".unzip-"

    static func indexedFlagKey(forEvent number: Int) -> String {
        "\(indexedFlagKeyPrefix)\(number)"
    }

    static let corporateUpdateDateKeyPrefix = "Database.Corporate.UpdateDate."

    static func corporateUpdateDateKey(forEvent number: Int) -> String {
        "\(corporateUpdateDateKeyPrefix)\(number)"
    }

    nonisolated static func corporateDatabaseName(for number: Int) -> String {
        "webcatalog\(number)Booth.db"
    }

    func cachedDecodedImage(_ key: String) -> UIImage? {
        decodedImageCache.object(forKey: key as NSString)
    }

    func cacheDecodedImage(_ image: UIImage, key: String, cost: Int) {
        decodedImageCache.setObject(image, forKey: key as NSString, cost: cost)
    }

    public func clearDecodedImages() {
        decodedImageCache.removeAllObjects()
    }

    public func hasCircleImage(_ id: Int) -> Bool {
        circleImageIDs.contains(id)
    }

    // MARK: Database Connection

    public func getTextDatabase() -> Connection? {
        if let textDatabaseURL, textDatabase == nil {
            #if DEBUG
            debugPrint("Database: Connecting to text database at \(textDatabaseURL.path(percentEncoded: false))")
            #endif
            textDatabase = try? Connection(textDatabaseURL.path(percentEncoded: false), readonly: true)
            Self.applyReadOnlyPragmas(to: textDatabase)
        }
        return textDatabase
    }

    public func getImageDatabase() -> Connection? {
        if let imageDatabaseURL, imageDatabase == nil {
            #if DEBUG
            debugPrint("Database: Connecting to image database at \(imageDatabaseURL.path(percentEncoded: false))")
            #endif
            imageDatabase = try? Connection(imageDatabaseURL.path(percentEncoded: false), readonly: true)
        }
        return imageDatabase
    }

    public func getCorporateDatabase() -> Connection? {
        if let corporateDatabaseURL, corporateDatabase == nil {
            corporateDatabase = try? Connection(corporateDatabaseURL.path(percentEncoded: false), readonly: true)
        }
        return corporateDatabase
    }

    private nonisolated static func applyReadOnlyPragmas(to connection: Connection?) {
        guard let connection else { return }
        try? connection.execute(
            """
            PRAGMA cache_size = -16000;
            PRAGMA temp_store = MEMORY;
            PRAGMA query_only = ON;
            """
        )
    }

    public func newReadOnlyTextConnection() -> Connection? {
        guard let textDatabaseURL else { return nil }
        let connection = try? Connection(textDatabaseURL.path(percentEncoded: false), readonly: true)
        Self.applyReadOnlyPragmas(to: connection)
        return connection
    }

    public func newReadOnlyImageConnection() -> Connection? {
        guard let imageDatabaseURL else { return nil }
        return try? Connection(imageDatabaseURL.path(percentEncoded: false), readonly: true)
    }

    private func clearMetadataCaches() {
        cachedDates = nil
        cachedMaps = nil
        cachedBlocks = nil
        cachedGenres = nil
    }

    public func disconnect() {
        #if DEBUG
        debugPrint("Database: Disconnecting...")
        #endif
        textDatabase = nil
        imageDatabase = nil
        corporateDatabase = nil
        clearMetadataCaches()
    }

    private struct PreparedEventDatabases: @unchecked Sendable {
        let textDatabaseURL: URL?
        let imageDatabaseURL: URL?
        let corporateDatabaseURL: URL?
        let textDatabase: Connection?
        let imageDatabase: Connection?
        let dates: [ComiketDate]?
        let maps: [ComiketMap]?
        let blocks: [ComiketBlock]?
        let genres: [ComiketGenre]?
        let predecodedMapImageKey: String?
        let predecodedMapImage: UIImage?
    }

    @ObservationIgnored private var prewarmEventNumber: Int?
    @ObservationIgnored private var prewarmTask: Task<PreparedEventDatabases, Never>?

    public func prewarm(
        eventNumber: Int,
        selectedDateID: Int?,
        selectedMapID: Int?,
        useHighResolutionMaps: Bool
    ) {
        guard eventNumber > 0, prewarmTask == nil else { return }
        let dataStoreURL = self.dataStoreURL
        let groupContainerURL = Database.groupContainerURL
        prewarmEventNumber = eventNumber
        prewarmTask = Task.detached(priority: .userInitiated) {
            Self.prepareOffMainActor(
                eventNumber: eventNumber,
                dataStoreURL: dataStoreURL,
                groupContainerURL: groupContainerURL,
                selectedDateID: selectedDateID,
                selectedMapID: selectedMapID,
                useHighResolutionMaps: useHighResolutionMaps
            )
        }
    }

    public func prepareAsync(for event: WebCatalogEvent.Response.Event) async {
        disconnect()
        #if DEBUG
        debugPrint("Database: Preparing async for event \(event.number)...")
        #endif
        let prepared: PreparedEventDatabases
        if prewarmEventNumber == event.number, let task = prewarmTask {
            prewarmEventNumber = nil
            prewarmTask = nil
            prepared = await task.value
        } else {
            prewarmTask?.cancel()
            prewarmEventNumber = nil
            prewarmTask = nil
            let dataStoreURL = self.dataStoreURL
            let groupContainerURL = Database.groupContainerURL
            let eventNumber = event.number
            prepared = await Task.detached(priority: .userInitiated) {
                Self.prepareOffMainActor(
                    eventNumber: eventNumber,
                    dataStoreURL: dataStoreURL,
                    groupContainerURL: groupContainerURL,
                    selectedDateID: nil,
                    selectedMapID: nil,
                    useHighResolutionMaps: nil
                )
            }.value
        }

        self.textDatabaseURL = prepared.textDatabaseURL
        self.imageDatabaseURL = prepared.imageDatabaseURL
        self.corporateDatabaseURL = prepared.corporateDatabaseURL
        self.textDatabase = prepared.textDatabase
        self.imageDatabase = prepared.imageDatabase
        self.cachedDates = prepared.dates
        self.cachedMaps = prepared.maps
        self.cachedBlocks = prepared.blocks
        self.cachedGenres = prepared.genres
        if let key = prepared.predecodedMapImageKey, let image = prepared.predecodedMapImage {
            cacheDecodedImage(image, key: key, cost: decodedCost(of: image))
        }
        self.corporateLoadCount += 1
    }

    private struct PreparedCustomEventDatabases: @unchecked Sendable {
        let textDatabase: Connection?
        let imageDatabase: Connection?
        let dates: [ComiketDate]?
        let maps: [ComiketMap]?
        let blocks: [ComiketBlock]?
        let genres: [ComiketGenre]?
        let commonNames: Set<String>
        let circleIDs: Set<Int>
    }

    public func prepareCustomEvent(textDatabaseURL: URL, imageDatabaseURL: URL) async {
        disconnect()
        clearDecodedImages()
        commonImageNames.removeAll()
        circleImageIDs.removeAll()

        let textPath = textDatabaseURL.path(percentEncoded: false)
        let imagePath = imageDatabaseURL.path(percentEncoded: false)

        let prepared = await Task.detached(priority: .userInitiated) {
            let textConn = try? Connection(textPath, readonly: true)
            Self.applyReadOnlyPragmas(to: textConn)
            let imageConn = try? Connection(imagePath, readonly: true)

            let dates = textConn.map { Self.readDates(from: $0) }
            let maps = textConn.map { Self.readMaps(from: $0) }
            let blocks = textConn.map { Self.readBlocks(from: $0) }
            let genres = textConn.map { Self.readGenres(from: $0) }
            let commonNames = imageConn.flatMap { Self.readCommonImageNames(from: $0) } ?? []
            let circleIDs = imageConn.flatMap { Self.readCircleImageIDs(from: $0) } ?? []

            return PreparedCustomEventDatabases(
                textDatabase: textConn,
                imageDatabase: imageConn,
                dates: dates,
                maps: maps,
                blocks: blocks,
                genres: genres,
                commonNames: commonNames,
                circleIDs: circleIDs
            )
        }.value

        self.textDatabaseURL = textDatabaseURL
        self.imageDatabaseURL = imageDatabaseURL
        self.corporateDatabaseURL = nil
        self.textDatabase = prepared.textDatabase
        self.imageDatabase = prepared.imageDatabase
        self.cachedDates = prepared.dates
        self.cachedMaps = prepared.maps
        self.cachedBlocks = prepared.blocks
        self.cachedGenres = prepared.genres
        self.commonImageNames = prepared.commonNames
        self.circleImageIDs = prepared.circleIDs
        self.commonImagesLoadCount += 1
        self.circleImagesLoadCount += 1
    }

    private nonisolated static func prepareOffMainActor(
        eventNumber: Int,
        dataStoreURL: URL?,
        groupContainerURL: URL?,
        selectedDateID: Int?,
        selectedMapID: Int?,
        useHighResolutionMaps: Bool?
    ) -> PreparedEventDatabases {
        guard let dataStoreURL else {
            return PreparedEventDatabases(
                textDatabaseURL: nil,
                imageDatabaseURL: nil,
                corporateDatabaseURL: nil,
                textDatabase: nil,
                imageDatabase: nil,
                dates: nil,
                maps: nil,
                blocks: nil,
                genres: nil,
                predecodedMapImageKey: nil,
                predecodedMapImage: nil
            )
        }

        let fileManager = FileManager.default
        let localTextURL = dataStoreURL.appending(path: "webcatalog\(eventNumber).db")
        let groupTextURL = groupContainerURL?.appending(path: "webcatalog\(eventNumber).db")

        if fileManager.fileExists(atPath: localTextURL.path(percentEncoded: false)),
           let groupTextURL {
            do {
                try? fileManager.removeItem(at: groupTextURL)
                try fileManager.moveItem(at: localTextURL, to: groupTextURL)
            } catch {
                debugPrint("Database: Failed to migrate to group container: \(error.localizedDescription)")
            }
        }

        let resolvedTextURL: URL?
        if let groupTextURL, fileManager.fileExists(atPath: groupTextURL.path(percentEncoded: false)) {
            resolvedTextURL = groupTextURL
        } else if fileManager.fileExists(atPath: localTextURL.path(percentEncoded: false)) {
            resolvedTextURL = localTextURL
        } else {
            resolvedTextURL = nil
        }

        let localImageURL = dataStoreURL.appending(path: "webcatalog\(eventNumber)Image1.db")
        let resolvedImageURL = fileManager.fileExists(atPath: localImageURL.path(percentEncoded: false))
            ? localImageURL : nil

        let localCorporateURL = dataStoreURL.appending(path: Database.corporateDatabaseName(for: eventNumber))
        let resolvedCorporateURL = fileManager.fileExists(atPath: localCorporateURL.path(percentEncoded: false))
            ? localCorporateURL : nil

        let textConnection: Connection?
        if let resolvedTextURL {
            let conn = try? Connection(resolvedTextURL.path(percentEncoded: false), readonly: true)
            applyReadOnlyPragmas(to: conn)
            textConnection = conn
        } else {
            textConnection = nil
        }

        let imageConnection: Connection?
        if let resolvedImageURL {
            imageConnection = try? Connection(resolvedImageURL.path(percentEncoded: false), readonly: true)
        } else {
            imageConnection = nil
        }

        let dates = textConnection.map { readDates(from: $0) }
        let maps = textConnection.map { readMaps(from: $0) }
        let blocks = textConnection.map { readBlocks(from: $0) }
        let genres = textConnection.map { readGenres(from: $0) }

        var predecodedKey: String?
        var predecodedImage: UIImage?
        if let useHD = useHighResolutionMaps,
           let imageConnection,
           let dates, let maps {
            let targetDate = selectedDateID.flatMap { id in dates.first(where: { $0.id == id }) } ?? dates.first
            let targetMap = selectedMapID.flatMap { id in maps.first(where: { $0.id == id }) } ?? maps.first
            if let targetDate, let targetMap, let hall = ComiketHall(rawValue: targetMap.filename) {
                let imageName = "\(useHD ? "LWMP" : "WMP")\(targetDate.id)\(hall.rawValue)"
                if let data = readCommonImageData(from: imageConnection, name: imageName),
                   let image = UIImage(data: data) {
                    predecodedKey = "common:\(imageName)"
                    predecodedImage = image.preparingForDisplay() ?? image
                }
            }
        }

        return PreparedEventDatabases(
            textDatabaseURL: resolvedTextURL,
            imageDatabaseURL: resolvedImageURL,
            corporateDatabaseURL: resolvedCorporateURL,
            textDatabase: textConnection,
            imageDatabase: imageConnection,
            dates: dates,
            maps: maps,
            blocks: blocks,
            genres: genres,
            predecodedMapImageKey: predecodedKey,
            predecodedMapImage: predecodedImage
        )
    }

    public func prepare(for event: WebCatalogEvent.Response.Event) {
        disconnect()
        #if DEBUG
        debugPrint("Database: Preparing for event \(event.number)...")
        #endif
        if let dataStoreURL {
            let textDatabaseURL = dataStoreURL.appending(path: "webcatalog\(event.number).db")
            let groupTextDatabaseURL = Database.groupContainerURL?
                .appending(path: "webcatalog\(event.number).db")

            if FileManager.default.fileExists(atPath: textDatabaseURL.path(percentEncoded: false)) {
                migrateTextDatabaseToGroupContainer(textDatabaseURL, eventNumber: event.number)
            }

            if let groupTextDatabaseURL,
               FileManager.default.fileExists(atPath: groupTextDatabaseURL.path(percentEncoded: false)) {
                #if DEBUG
                debugPrint("Database: Found text database in group container.")
                #endif
                self.textDatabaseURL = groupTextDatabaseURL
            } else if FileManager.default.fileExists(atPath: textDatabaseURL.path(percentEncoded: false)) {
                #if DEBUG
                debugPrint("Database: Found text database.")
                #endif
                self.textDatabaseURL = textDatabaseURL
            }

            let imageDatabaseURL = dataStoreURL.appending(path: "webcatalog\(event.number)Image1.db")
            if FileManager.default.fileExists(atPath: imageDatabaseURL.path(percentEncoded: false)) {
                #if DEBUG
                debugPrint("Database: Found image database.")
                #endif
                self.imageDatabaseURL = imageDatabaseURL
            }

            let corporateDatabaseURL = dataStoreURL.appending(path: Database.corporateDatabaseName(for: event.number))
            if FileManager.default.fileExists(atPath: corporateDatabaseURL.path(percentEncoded: false)) {
                self.corporateDatabaseURL = corporateDatabaseURL
            } else {
                self.corporateDatabaseURL = nil
            }
            corporateLoadCount += 1
        }
    }

    private func migrateTextDatabaseToGroupContainer(_ sourceURL: URL, eventNumber: Int) {
        guard let groupContainerURL = Database.groupContainerURL else { return }
        let destinationURL = groupContainerURL.appending(path: "webcatalog\(eventNumber).db")

        do {
            try? FileManager.default.removeItem(at: destinationURL)
            try FileManager.default.moveItem(at: sourceURL, to: destinationURL)
            #if DEBUG
            debugPrint("Database: Migrated text database to group container.")
            #endif
        } catch {
            debugPrint("Database: Failed to migrate to group container: \(error.localizedDescription)")
        }
    }

    public func delete() {
        prewarmTask?.cancel()
        prewarmTask = nil
        prewarmEventNumber = nil
        if let dataStoreURL {
            textDatabaseURL = nil
            imageDatabaseURL = nil
            databaseInformation = nil
            textDatabase = nil
            imageDatabase = nil
            corporateDatabase = nil
            corporateDatabaseURL = nil
            corporateLoadCount += 1
            commonImageNames.removeAll()
            circleImageIDs.removeAll()
            decodedImageCache.removeAllObjects()
            clearMetadataCaches()
            for key in UserDefaults.standard.dictionaryRepresentation().keys
            where key.hasPrefix(Database.indexedFlagKeyPrefix)
                || key.hasPrefix(Database.corporateUpdateDateKeyPrefix) {
                UserDefaults.standard.removeObject(forKey: key)
            }
            try? FileManager.default.removeItem(at: dataStoreURL)
        }
    }

    public func delete(event: WebCatalogEvent.Response.Event) {
        if prewarmEventNumber == event.number {
            prewarmTask?.cancel()
            prewarmTask = nil
            prewarmEventNumber = nil
        }
        if let dataStoreURL {
            let targetTextDatabaseURL = dataStoreURL.appending(path: "webcatalog\(event.number).db")
            let targetImageDatabaseURL = dataStoreURL.appending(path: "webcatalog\(event.number)Image1.db")
            let groupTextDatabaseURL = Database.groupContainerURL?
                .appending(path: "webcatalog\(event.number).db")

            if textDatabaseURL == targetTextDatabaseURL || textDatabaseURL == groupTextDatabaseURL {
                textDatabase = nil
                textDatabaseURL = nil
                databaseInformation = nil
                clearMetadataCaches()
            }
            if imageDatabaseURL == targetImageDatabaseURL {
                imageDatabase = nil
                imageDatabaseURL = nil
                commonImageNames.removeAll()
                circleImageIDs.removeAll()
                decodedImageCache.removeAllObjects()
            }

            let targetCorporateDatabaseURL = dataStoreURL
                .appending(path: Database.corporateDatabaseName(for: event.number))
            if corporateDatabaseURL == targetCorporateDatabaseURL {
                corporateDatabase = nil
                corporateDatabaseURL = nil
                corporateLoadCount += 1
            }

            UserDefaults.standard.removeObject(forKey: Database.indexedFlagKey(forEvent: event.number))
            UserDefaults.standard.removeObject(forKey: Database.corporateUpdateDateKey(forEvent: event.number))

            try? FileManager.default.removeItem(at: targetCorporateDatabaseURL)
            try? FileManager.default.removeItem(at: targetTextDatabaseURL)
            try? FileManager.default.removeItem(at: targetImageDatabaseURL)
            if let groupTextDatabaseURL {
                try? FileManager.default.removeItem(at: groupTextDatabaseURL)
            }
        }
    }

    public func reset() {
        #if DEBUG
        debugPrint("Database: Resetting...")
        #endif
        textDatabaseURL = nil
        imageDatabaseURL = nil
        textDatabase = nil
        imageDatabase = nil
        corporateDatabase = nil
        corporateDatabaseURL = nil
        decodedImageCache.removeAllObjects()
        commonImageNames.removeAll()
        circleImageIDs.removeAll()
        clearMetadataCaches()
    }

    // MARK: Loading

    public func loadCommonImages() async {
        guard let imageDatabasePath = imageDatabaseURL?.path(percentEncoded: false) else { return }
        let loaded = await Task.detached(priority: .utility) {
            guard let connection = try? Connection(imageDatabasePath, readonly: true) else { return nil as Set<String>? }
            return Self.readCommonImageNames(from: connection)
        }.value
        if let loaded {
            self.commonImageNames = loaded
            self.commonImagesLoadCount += 1
        }
    }

    public func loadCircleImages() async {
        guard let imageDatabasePath = imageDatabaseURL?.path(percentEncoded: false) else { return }
        let loaded = await Task.detached(priority: .utility) {
            guard let connection = try? Connection(imageDatabasePath, readonly: true) else { return nil as Set<Int>? }
            return Self.readCircleImageIDs(from: connection)
        }.value
        if let loaded {
            self.circleImageIDs = loaded
            self.circleImagesLoadCount += 1
        }
    }

    private nonisolated static func readCommonImageNames(from imageDatabase: Connection) -> Set<String>? {
        do {
            let colName = Expression<String>("name")
            let table = Table("ComiketCommonImage").select(colName)
            return try Set(imageDatabase.prepare(table).map { $0[colName] })
        } catch {
            debugPrint(error.localizedDescription)
            return nil
        }
    }

    private nonisolated static func readCircleImageIDs(from imageDatabase: Connection) -> Set<Int>? {
        do {
            let colID = Expression<Int>("id")
            let table = Table("ComiketCircleImage").select(colID)
            return try Set(imageDatabase.prepare(table).map { $0[colID] })
        } catch {
            debugPrint(error.localizedDescription)
            return nil
        }
    }

    public nonisolated static func readCircleImageData(from imageDatabase: Connection, id: Int) -> Data? {
        do {
            let colID = Expression<Int>("id")
            let colCutImage = Expression<Data>("cutImage")
            let query = Table("ComiketCircleImage").select(colCutImage).filter(colID == id)
            return try imageDatabase.pluck(query)?[colCutImage]
        } catch {
            debugPrint(error.localizedDescription)
            return nil
        }
    }

    nonisolated static func readCommonImageData(from imageDatabase: Connection, name: String) -> Data? {
        do {
            let colName = Expression<String>("name")
            let colImage = Expression<Data>("image")
            let query = Table("ComiketCommonImage").select(colImage).filter(colName == name)
            return try imageDatabase.pluck(query)?[colImage]
        } catch {
            debugPrint(error.localizedDescription)
            return nil
        }
    }
}
