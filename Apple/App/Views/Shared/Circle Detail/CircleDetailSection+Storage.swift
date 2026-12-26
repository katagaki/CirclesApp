import Foundation

extension CircleDetailSection {

    static func decodeOrder(_ string: String) -> [CircleDetailSection] {
        guard !string.isEmpty, let data = string.data(using: .utf8),
              let rawValues = try? JSONDecoder().decode([Int].self, from: data) else {
            return defaultOrder
        }
        var sections = rawValues.compactMap { CircleDetailSection(rawValue: $0) }
        for section in allCases where !sections.contains(section) {
            sections.append(section)
        }
        return sections
    }

    static func decodeHidden(_ string: String) -> [CircleDetailSection] {
        guard !string.isEmpty, let data = string.data(using: .utf8),
              let rawValues = try? JSONDecoder().decode([Int].self, from: data) else {
            return []
        }
        return rawValues.compactMap { CircleDetailSection(rawValue: $0) }
    }
}
