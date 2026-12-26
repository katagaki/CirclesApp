import Foundation
import SwiftUI
import UserNotifications

struct NotificationItem: Identifiable {
    var id: String = UUID().uuidString
    var day: Int
    var eventDate: Date
    var participation: String
    var time: Time

    init(day: Int, eventDate: Date, participation: String, time: Time) {
        self.day = day
        self.eventDate = eventDate
        self.participation = participation
        self.time = time
    }

    init(_ userInfo: [AnyHashable: Any]) {
        if let id = userInfo["id"] as? String,
           let day = userInfo["day"] as? Int,
            let eventDate = userInfo["eventDate"] as? Date,
            let participation = userInfo["participation"] as? String,
            let time = userInfo["time"] as? String {
            self.id = id
            self.day = day
            self.eventDate = eventDate
            self.participation = participation
            self.time = Time(rawValue: time)!
        } else {
            self.day = -1
            self.eventDate = Date()
            self.participation = ""
            self.time = .start
        }
    }

    var title: LocalizedStringKey {
        switch time {
        case .hoursPrior4:
            return LocalizedStringKey("Notifier.Prior.4H")
        case .hoursPrior3:
            return LocalizedStringKey("Notifier.Prior.3H")
        case .hoursPrior2:
            return LocalizedStringKey("Notifier.Prior.2H")
        case .hoursPrior1:
            return LocalizedStringKey("Notifier.Prior.1H")
        case .minutesPrior30:
            return LocalizedStringKey("Notifier.Prior.30Min")
        case .start:
            return LocalizedStringKey("Notifier.Entry")
        case .endCircles:
            return LocalizedStringKey("Notifier.CircleEnd")
        case .endCorporate:
            return LocalizedStringKey("Notifier.CorporateEnd")
        }
    }

    static func entryTime(for participation: String) -> (hour: Int, minute: Int)? {
        switch participation {
        case "Early": (10, 30)
        case "ChangingRoom", "AM": (11, 0)
        case "PM": (12, 30)
        case "Circle": (8, 0)
        default: nil
        }
    }

    var timeString: LocalizedStringKey {
        if let (hour, minutes) = Self.entryTime(for: participation) {
            switch time {
            case .hoursPrior4:
                return "\(String(format: "%02d", hour - 4)):\(String(format: "%02d", minutes))"
            case .hoursPrior3:
                return "\(String(format: "%02d", hour - 3)):\(String(format: "%02d", minutes))"
            case .hoursPrior2:
                return "\(String(format: "%02d", hour - 2)):\(String(format: "%02d", minutes))"
            case .hoursPrior1:
                return "\(String(format: "%02d", hour - 1)):\(String(format: "%02d", minutes))"
            case .minutesPrior30:
                if minutes >= 30 {
                    return "\(String(format: "%02d", hour)):\(String(format: "%02d", minutes - 30))"
                } else {
                    return "\(String(format: "%02d", hour - 1)):\(String(format: "%02d", minutes + 60 - 30))"
                }
            case .start:
                return "\(String(format: "%02d", hour)):\(String(format: "%02d", minutes))"
            case .endCircles:
                return "16:00"
            case .endCorporate:
                return "17:00"
            }
        }
        return ""
    }

    func requestObject() -> UNNotificationRequest? {
        let contents = UNMutableNotificationContent()
        contents.userInfo = [
            "id": id,
            "day": day,
            "eventDate": eventDate,
            "participation": participation,
            "time": time.rawValue
        ]
        switch time {
        case .hoursPrior4, .hoursPrior3, .hoursPrior2, .hoursPrior1, .minutesPrior30:
            contents.title = String(localized: "Notifier.\(day).Prior.Title")
        case .start:
            contents.title = String(localized: "Notifier.\(day).StartOfEvent.Title")
        case .endCircles, .endCorporate:
            contents.title = String(localized: "Notifier.\(day).EndOfEvent.Title")
        }
        switch time {
        case .hoursPrior4:
            contents.body = String(localized: "Notifier.Prior.4H.Body")
        case .hoursPrior3:
            contents.body = String(localized: "Notifier.Prior.3H.Body")
        case .hoursPrior2:
            contents.body = String(localized: "Notifier.Prior.2H.Body")
        case .hoursPrior1:
            contents.body = String(localized: "Notifier.Prior.1H.Body")
        case .minutesPrior30:
            contents.body = String(localized: "Notifier.Prior.30Min.Body")
        case .start:
            contents.body = String(localized: "Notifier.StartOfEvent.Body")
        case .endCircles:
            contents.body = String(localized: "Notifier.CircleEnd.Body")
        case .endCorporate:
            contents.body = String(localized: "Notifier.CorporateEnd.Body")
        }
        contents.sound = UNNotificationSound.default

        let entry = Self.entryTime(for: participation) ?? (hour: 10, minute: 30)
        var trigger: UNCalendarNotificationTrigger?
        let calendar = Calendar.current
        var dateComponents: DateComponents = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: eventDate
        )
        switch time {
        case .hoursPrior4, .hoursPrior3, .hoursPrior2, .hoursPrior1, .minutesPrior30:
            let leadMinutes = switch time {
            case .hoursPrior4: 240
            case .hoursPrior3: 180
            case .hoursPrior2: 120
            case .hoursPrior1: 60
            default: 30
            }
            let minutes = entry.hour * 60 + entry.minute - leadMinutes
            dateComponents.hour = minutes / 60
            dateComponents.minute = minutes % 60
        case .start:
            dateComponents.hour = entry.hour
            dateComponents.minute = entry.minute
        case .endCircles:
            dateComponents.hour = 16
            dateComponents.minute = 0
        case .endCorporate:
            dateComponents.hour = 17
            dateComponents.minute = 0
        }
        if let identifier = identifier(from: dateComponents) {
            trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)
            return UNNotificationRequest(
                identifier: identifier,
                content: contents,
                trigger: trigger
            )
        }
        return nil
    }

    func identifier(from components: DateComponents) -> String? {
        if let year = components.year, let month = components.month, let day = components.day,
           let hour = components.hour, let minute = components.minute {
            return "\(year)-\(month)-\(day)-\(hour)-\(minute)"
        }
        return nil
    }

    enum Time: String, Codable {
        case hoursPrior4
        case hoursPrior3
        case hoursPrior2
        case hoursPrior1
        case minutesPrior30
        case start
        case endCircles
        case endCorporate
    }
}
