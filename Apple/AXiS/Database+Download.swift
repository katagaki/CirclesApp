import RADiUS
import SQLite
import UIKit
import ZIPFoundation

extension Database {

    public func downloadTextDatabase(
        for event: WebCatalogEvent.Response.Event,
        authToken: OpenIDToken,
        updateProgress: @escaping (Double?) async -> Void
    ) async {
        self.textDatabaseURL = await download(
            for: event, of: .text, authToken: authToken, updateProgress: updateProgress
        )
    }

    public func downloadImageDatabase(
        for event: WebCatalogEvent.Response.Event,
        authToken: OpenIDToken,
        updateProgress: @escaping (Double?) async -> Void
    ) async {
        self.imageDatabaseURL = await download(
            for: event, of: .images, authToken: authToken, updateProgress: updateProgress
        )
    }

    public func download(
        for event: WebCatalogEvent.Response.Event,
        of type: DatabaseType,
        authToken: OpenIDToken,
        updateProgress: @escaping (Double?) async -> Void
    ) async -> URL? {
        var databaseNameSuffix: String = ""
        switch type {
        case .text: break
        case .images: databaseNameSuffix = "Image1"
        }

        if let dataStoreURL {
            let databaseURL = dataStoreURL.appending(path: "webcatalog\(event.number)\(databaseNameSuffix).db")
#if DEBUG
            debugPrint(databaseURL)
#endif
            if FileManager.default.fileExists(atPath: databaseURL.path(percentEncoded: false)) {
                return databaseURL
            } else {
                if !FileManager.default.fileExists(atPath: dataStoreURL.path()) {
                    try? FileManager.default.createDirectory(
                        at: dataStoreURL, withIntermediateDirectories: false
                    )
                }
            }
        }

        var downloadedDatabaseURL: URL?
        var request = urlRequestForWebCatalogAPI("All", authToken: authToken)
        let parameters: [String: String] = ["event_id": String(event.id), "event_no": String(event.number)]

        request.httpBody = parameters
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        if let (data, _) = try? await URLSession.shared.data(for: request),
           let databaseInformation = try? JSONDecoder().decode(WebCatalogDatabase.self, from: data) {
            self.databaseInformation = databaseInformation
        }

        if let databaseInformation = self.databaseInformation {
            switch type {
            case .text: downloadedDatabaseURL = databaseInformation.response.databaseForText()
            case .images: downloadedDatabaseURL = databaseInformation.response.databaseFor211By300Images()
            }
        }

        let databaseZippedURL = await download(downloadedDatabaseURL, updateProgress: updateProgress)
        await updateProgress(nil)

        if let databaseZippedURL {
            return await unzip(databaseZippedURL)
        }

        return nil
    }

    public func fetchDownloadSizes(
        for event: WebCatalogEvent.Response.Event,
        authToken: OpenIDToken
    ) async -> Int64? {
        var request = urlRequestForWebCatalogAPI("All", authToken: authToken)
        let parameters: [String: String] = ["event_id": String(event.id), "event_no": String(event.number)]
        request.httpBody = parameters
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        async let corporateInfo = corporateDatabaseInformation(for: event, authToken: authToken)
        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let info = try? JSONDecoder().decode(WebCatalogDatabase.self, from: data) else {
            return nil
        }

        self.databaseInformation = info

        let urls = [
            info.response.databaseForText(),
            info.response.databaseFor211By300Images(),
            await corporateInfo?.response.databaseForCorporateBooths()
        ].compactMap { $0 }

        var totalSize: Int64 = 0
        for url in urls {
            var headRequest = URLRequest(url: url, timeoutInterval: circleMsHeadTimeout)
            headRequest.httpMethod = "HEAD"
            if let (_, response) = try? await URLSession.shared.data(for: headRequest),
               let httpResponse = response as? HTTPURLResponse,
               let contentLength = httpResponse.value(forHTTPHeaderField: "Content-Length"),
               let length = Int64(contentLength) {
                totalSize += length
            }
        }

        return totalSize > 0 ? totalSize : nil
    }

    public func isDownloaded(for event: WebCatalogEvent.Response.Event) -> Bool {
        if let dataStoreURL {
            let textDatabaseURL = dataStoreURL.appending(path: "webcatalog\(event.number).db")
            let groupTextDatabaseURL = Database.groupContainerURL?
                .appending(path: "webcatalog\(event.number).db")
            let imageDatabaseURL = dataStoreURL.appending(path: "webcatalog\(event.number)Image1.db")
            let textExists = FileManager.default.fileExists(atPath: textDatabaseURL.path(percentEncoded: false))
                || (groupTextDatabaseURL.map {
                    FileManager.default.fileExists(atPath: $0.path(percentEncoded: false))
                } ?? false)
            let imageExists = FileManager.default.fileExists(atPath: imageDatabaseURL.path(percentEncoded: false))
            return textExists && imageExists
        }
        return false
    }

    public func download(_ url: URL?, updateProgress: @escaping (Double?) async -> Void) async -> URL? {
        if let url = url, let dataStoreURL {
            do {
                let downloader: Downloader = Downloader()
                return try await downloader.download(from: url, to: dataStoreURL) { progress in
                    await updateProgress(progress)
                }
            } catch {
                debugPrint(error.localizedDescription)
                return nil
            }
        }
        return nil
    }

    public func unzip(_ url: URL?) async -> URL? {
        guard let url, let dataStoreURL else { return nil }
        return await Task.detached(priority: .userInitiated) {
            Self.unzipLock.withLock { Self.unzip(url, into: dataStoreURL) }
        }.value
    }

    private nonisolated static let unzipLock = NSLock()

    private nonisolated static func unzip(_ url: URL, into dataStoreURL: URL) -> URL? {
        removeStagingDirectories(in: dataStoreURL)

        let stagingURL = dataStoreURL.appending(path: "\(Database.stagingDirectoryPrefix)\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: stagingURL) }

        do {
            try FileManager.default.createDirectory(at: stagingURL, withIntermediateDirectories: true)
            try FileManager.default.unzipItem(at: url, to: stagingURL)
            guard let archive = try? Archive(url: url, accessMode: .read, pathEncoding: .utf8),
                  let firstFileInArchive = archive.first(where: { _ in return true }) else {
                return nil
            }
            let destinationURL = dataStoreURL.appending(path: firstFileInArchive.path)
            try? FileManager.default.removeItem(at: destinationURL)
            try FileManager.default.moveItem(
                at: stagingURL.appending(path: firstFileInArchive.path), to: destinationURL
            )
            try? FileManager.default.removeItem(at: url)
            return destinationURL
        } catch {
            debugPrint(error.localizedDescription)
            return nil
        }
    }

    private nonisolated static func removeStagingDirectories(in dataStoreURL: URL) {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: dataStoreURL, includingPropertiesForKeys: nil
        )) ?? []
        for url in contents where url.lastPathComponent.hasPrefix(Database.stagingDirectoryPrefix) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    public func urlRequestForWebCatalogAPI(_ endpoint: String, authToken: OpenIDToken) -> URLRequest {
        let endpoint = URL(string: "\(circleMsAPIEndpoint)/CatalogBase/\(endpoint)/")!

        var request = URLRequest(url: endpoint, timeoutInterval: circleMsAPITimeout)
        request.httpMethod = "POST"
        request.setValue("Bearer \(authToken.accessToken)", forHTTPHeaderField: "Authorization")

        return request
    }

    // MARK: Indexing

    public func prepareIndexes(for event: WebCatalogEvent.Response.Event) async {
        let flagKey = Database.indexedFlagKey(forEvent: event.number)
        if UserDefaults.standard.bool(forKey: flagKey) { return }
        guard let textPath = textDatabaseURL?.path(percentEncoded: false),
              let imagePath = imageDatabaseURL?.path(percentEncoded: false) else { return }
        let didBuild = await Task.detached(priority: .userInitiated) {
            let textSuccess = Self.buildIndexes(atPath: textPath)
            let imageSuccess = Self.buildImageIndexes(atPath: imagePath)
            return textSuccess && imageSuccess
        }.value
        if didBuild {
            UserDefaults.standard.set(true, forKey: flagKey)
        }
    }

    private nonisolated static func buildImageIndexes(atPath path: String) -> Bool {
        guard let database = try? Connection(path, readonly: false) else { return false }
        return build([
            "CREATE INDEX IF NOT EXISTS idx_circleimage_id ON ComiketCircleImage(id)",
            "CREATE INDEX IF NOT EXISTS idx_commonimage_name ON ComiketCommonImage(name)"
        ], in: database)
    }

    private nonisolated static func build(_ statements: [String], in database: Connection) -> Bool {
        var isBuilt = true
        for statement in statements {
            do {
                try database.execute(statement)
            } catch {
                isBuilt = isBuilt && isPermanent(error)
            }
        }
        return isBuilt
    }

    /// A missing table never gets better, while a full disk or a locked file may.
    private nonisolated static func isPermanent(_ error: any Error) -> Bool {
        guard case SQLite.Result.error(_, let code) = error else { return false }
        return code == 1
    }

    private nonisolated static func buildIndexes(atPath path: String) -> Bool {
        guard let database = try? Connection(path, readonly: false) else { return false }
        let indexStatements = [
            "CREATE INDEX IF NOT EXISTS idx_circlewc_block ON ComiketCircleWC(blockId)",
            "CREATE INDEX IF NOT EXISTS idx_circlewc_genre ON ComiketCircleWC(genreId)",
            "CREATE INDEX IF NOT EXISTS idx_circlewc_day ON ComiketCircleWC(day)",
            "CREATE INDEX IF NOT EXISTS idx_circlewc_day_block ON ComiketCircleWC(day, blockId)",
            "CREATE INDEX IF NOT EXISTS idx_extend_wcid ON ComiketCircleExtend(WCId)",
            "CREATE INDEX IF NOT EXISTS idx_mapping_map ON ComiketMappingWC(mapId)",
            "CREATE INDEX IF NOT EXISTS idx_mapping_block ON ComiketMappingWC(blockId)",
            "CREATE INDEX IF NOT EXISTS idx_layout_map ON ComiketLayoutWC(mapId)"
        ]
        let isIndexed = build(indexStatements, in: database)
        return buildSearchIndex(in: database) && isIndexed
    }

    private nonisolated static func buildSearchIndex(in database: Connection) -> Bool {
        let sourceCount = Self.rowCount(in: database, of: "ComiketCircleWC")
        if Self.tableExists("CircleSearchFTS", in: database) {
            // A table left empty by an interrupted build silently breaks search,
            // since ftsSearch then returns [] instead of falling back to LIKE.
            if Self.rowCount(in: database, of: "CircleSearchFTS") == sourceCount {
                return true
            }
            try? database.execute("DROP TABLE IF EXISTS CircleSearchFTS")
        }
        do {
            try database.transaction {
                try database.run(
                    """
                    CREATE VIRTUAL TABLE CircleSearchFTS USING fts5(
                        circleName, circleKana, penName,
                        content='ComiketCircleWC', content_rowid='id', tokenize='trigram'
                    )
                    """
                )
                try database.run(
                    """
                    INSERT INTO CircleSearchFTS(rowid, circleName, circleKana, penName)
                    SELECT id, circleName, circleKana, penName FROM ComiketCircleWC
                    """
                )
            }
            return true
        } catch {
            try? database.execute("DROP TABLE IF EXISTS CircleSearchFTS")
            return isPermanent(error)
        }
    }

    private nonisolated static func tableExists(_ name: String, in database: Connection) -> Bool {
        let rawCount = try? database.scalar(
            "SELECT count(*) FROM sqlite_master WHERE type='table' AND name=?", name
        )
        return (((rawCount ?? nil) as? Int64) ?? 0) > 0
    }

    private nonisolated static func rowCount(in database: Connection, of table: String) -> Int64 {
        let rawCount = try? database.scalar("SELECT count(*) FROM \"\(table)\"")
        return ((rawCount ?? nil) as? Int64) ?? -1
    }

}
