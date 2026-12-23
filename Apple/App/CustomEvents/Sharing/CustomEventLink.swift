import Foundation
import ORBiT

struct CustomEventLink: Codable, Hashable, Sendable {

    static let maxDays = 90

    var link: MapLink
    var includesCircles: Bool

    var isExpired: Bool { link.expires <= .now }

    static var defaultExpiry: Date { endOfDay(daysFromNow: 30) }

    static var expiryRange: ClosedRange<Date> {
        endOfDay(daysFromNow: 0)...endOfDay(daysFromNow: maxDays)
    }

    static func endOfDay(_ date: Date) -> Date {
        let calendar = Calendar.current
        let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date
        return nextDay.addingTimeInterval(-1.0)
    }

    private static func endOfDay(daysFromNow days: Int) -> Date {
        endOfDay(Calendar.current.date(byAdding: .day, value: days, to: .now) ?? .now)
    }
}
