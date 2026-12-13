import Foundation
import SQLite3

public enum AXiSExporter {

    public enum ExportError: Error {
        case cannotOpenDatabase(String)
        case sqlError(String)
    }

    public static func exportSQLite(
        result: DetectionResult,
        eventNumber: Int = 999,
        eventName: String = "Imported Event",
        mapName: String = "Imported Map",
        to url: URL
    ) throws {
        try? FileManager.default.removeItem(at: url)

        var db: OpaquePointer?
        guard sqlite3_open(url.path, &db) == SQLITE_OK, let db else {
            throw ExportError.cannotOpenDatabase(url.path)
        }
        defer { sqlite3_close(db) }

        let schema = """
        CREATE TABLE ComiketInfoWC (
            comiketNo INTEGER, comiketName TEXT,
            cutSizeW INTEGER, cutSizeH INTEGER,
            cutOriginX INTEGER, cutOriginY INTEGER,
            cutOffsetX INTEGER, cutOffsetY INTEGER,
            mapSizeW INTEGER, mapSizeH INTEGER,
            mapOriginX INTEGER, mapOriginY INTEGER,
            map2SizeW INTEGER, map2SizeH INTEGER,
            map2OriginX INTEGER, map2OriginY INTEGER
        );
        CREATE TABLE ComiketMapWC (
            comiketNo INTEGER, id INTEGER, name TEXT,
            filename TEXT, x INTEGER, y INTEGER, w INTEGER, h INTEGER,
            allFilename TEXT, x2 INTEGER, y2 INTEGER, w2 INTEGER, h2 INTEGER,
            rotate INTEGER
        );
        CREATE TABLE ComiketBlockWC (
            comiketNo INTEGER, id INTEGER, name TEXT, areaId INTEGER
        );
        CREATE TABLE ComiketLayoutWC (
            comiketNo INTEGER, blockId INTEGER, spaceNo INTEGER,
            xpos INTEGER, ypos INTEGER,
            xpos2 INTEGER, ypos2 INTEGER,
            layout INTEGER, mapId INTEGER, hallId INTEGER
        );
        """
        try exec(db, schema)

        let cellW = max(1, Int(result.modalCellSize.width.rounded()))
        let cellH = max(1, Int(result.modalCellSize.height.rounded()))

        try exec(
            db,
            """
            INSERT INTO ComiketInfoWC VALUES (
                \(eventNumber), '\(escape(eventName))',
                0, 0, 0, 0, 0, 0,
                \(cellW), \(cellH), 0, 0,
                \(cellW), \(cellH), 0, 0
            );
            INSERT INTO ComiketMapWC VALUES (
                \(eventNumber), 1, '\(escape(mapName))',
                'imported', 0, 0, \(result.imageWidth), \(result.imageHeight),
                'imported', 0, 0, \(result.imageWidth), \(result.imageHeight),
                0
            );
            """
        )

        var blockIDs: [String: Int] = [:]
        var nextBlockID = 1
        try exec(db, "BEGIN TRANSACTION;")
        for cell in result.cells {
            let blockName = cell.blockName ?? "?"
            let blockID: Int
            if let existing = blockIDs[blockName] {
                blockID = existing
            } else {
                blockID = nextBlockID
                nextBlockID += 1
                blockIDs[blockName] = blockID
                try exec(db, "INSERT INTO ComiketBlockWC VALUES (\(eventNumber), \(blockID), '\(escape(blockName))', 1);")
            }

            let spaceNo = cell.spaceNumber ?? 0
            let x = Int(cell.rect.minX.rounded())
            let y = Int(cell.rect.minY.rounded())
            try exec(
                db,
                "INSERT INTO ComiketLayoutWC VALUES (\(eventNumber), \(blockID), \(spaceNo), \(x), \(y), \(x), \(y), \(cell.layout.rawValue), 1, 1);"
            )
        }
        try exec(db, "COMMIT;")
    }

    private static func exec(_ db: OpaquePointer, _ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? "Unknown SQLite error"
            sqlite3_free(errMsg)
            throw ExportError.sqlError(msg)
        }
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "'", with: "''")
    }
}
