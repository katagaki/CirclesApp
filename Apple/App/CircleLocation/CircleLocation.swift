import Foundation

struct CircleLocation: Sendable {
    let circle: CircleSummary
    let date: Date
    let hall: String
    let handle: String?
    let map: CircleLocationMap

    static let timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .gmt

    func dayLabel(on date: Date) -> String {
        let weekday = Date.FormatStyle(timeZone: Self.timeZone).weekday(.wide).format(date)
        return "\(String(localized: "Shared.\(circle.day)th.Day"))  \(weekday)"
    }

    static func headline(_ text: String) -> String {
        let message = text.split(whereSeparator: \.isNewline).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return message.isEmpty ? String(localized: "Location.Title") : message
    }

    static func xHandle(_ text: String) -> String? {
        var name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.contains("/") {
            let address = name.contains("://") ? name : "https://\(name)"
            guard let url = URL(string: address),
                  ["http", "https"].contains(url.scheme?.lowercased()),
                  let host = url.host()?.lowercased(),
                  ["x.com", "twitter.com", "www.x.com", "www.twitter.com", "mobile.twitter.com"].contains(host),
                  url.pathComponents.count == 2 else { return nil }
            name = url.lastPathComponent
        }
        if name.first == "@" || name.first == "＠" { name.removeFirst() }
        guard name.wholeMatch(of: /[A-Za-z0-9_]{1,15}/) != nil else { return nil }
        return name
    }
}
