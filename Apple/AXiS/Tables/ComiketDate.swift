import Foundation
import SQLite

public final class ComiketDate: SQLiteable, Identifiable, Hashable {
    public static func == (lhs: ComiketDate, rhs: ComiketDate) -> Bool {
        return lhs.id == rhs.id && lhs.eventNumber == rhs.eventNumber
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(eventNumber)
    }

    public var eventNumber: Int
    public var id: Int
    public var date: Date

    private static let tokyoCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .gmt
        return calendar
    }()

    public required init(from row: Row) {
        let colEventNumber = Expression<Int>("comiketNo")
        let colID = Expression<Int>("id")
        let colYear = Expression<Int>("year")
        let colMonth = Expression<Int>("month")
        let colDay = Expression<Int>("day")

        self.eventNumber = row[colEventNumber]
        self.id = row[colID]

        var components = DateComponents()
        components.year = row[colYear]
        components.month = row[colMonth]
        components.day = row[colDay]

        if let date = Self.tokyoCalendar.date(from: components) {
            self.date = date
        } else {
            self.date = .distantPast
        }
    }
}
