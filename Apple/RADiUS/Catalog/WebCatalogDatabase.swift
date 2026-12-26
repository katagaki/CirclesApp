import Foundation

public struct WebCatalogDatabase: Codable, Sendable {
    public let status: String
    public let response: Response

    public struct Response: Codable, Sendable {
        public let urls: [String: String]
        public let hashes: [String: String]
        public let updateDate: String

        enum CodingKeys: String, CodingKey {
            case urls = "url"
            case hashes = "md5"
            case updateDate = "updatedate"
        }

        public func databaseForText() -> URL? {
            urls["textdb_sqlite3_zip_url_ssl"].flatMap(URL.init(string:))
        }

        public func databaseFor211By300Images() -> URL? {
            urls["imagedb1_zip_url_ssl"].flatMap(URL.init(string:))
        }

        public func databaseForCorporateBooths() -> URL? {
            urls["boothdb_zip_url_ssl"].flatMap(URL.init(string:))
        }
    }
}
