import Foundation

/// Pairs circles in a newer copy of a map with the ones already on this device.
struct SharedCircleMatcher {

    private struct Person: Hashable {
        let circleName: String
        let penName: String
        let dayID: Int

        init(_ circle: CustomCircle) {
            circleName = circle.circleName
            penName = circle.penName
            dayID = circle.dayID
        }
    }

    private struct Booth: Hashable {
        let mapID: Int
        let blockName: String
        let spaceNumber: Int
        let suffix: Int

        init(_ circle: CustomCircle) {
            mapID = circle.mapID
            blockName = circle.blockName
            spaceNumber = circle.spaceNumber
            suffix = circle.spaceNumberSuffix
        }
    }

    private struct Placement: Hashable {
        let person: Person
        let booth: Booth
    }

    /// Indexes of existing circles by index of incoming circle.
    private(set) var matches: [Int: Int] = [:]
    private var usedIndexes: Set<Int> = []

    init(existing: [CustomCircle], incoming: [CustomCircle]) {
        let bySourceID = Dictionary(
            existing.enumerated().compactMap { index, circle in circle.sourceID.map { ($0, index) } },
            uniquingKeysWith: { first, _ in first }
        )
        for (index, circle) in incoming.enumerated() {
            guard let match = bySourceID[circle.id],
                  Person(existing[match]) == Person(circle) || Booth(existing[match]) == Booth(circle) else { continue }
            pair(index, with: match)
        }
        pairUnique(existing, incoming) { Placement(person: Person($0), booth: Booth($0)) }
        pairUnique(existing, incoming) { Person($0) }
    }

    private mutating func pair(_ index: Int, with match: Int) {
        guard matches[index] == nil, usedIndexes.insert(match).inserted else { return }
        matches[index] = match
    }

    /// Only pairs circles whose key appears once on each side, so notes never land on a lookalike.
    private mutating func pairUnique<Key: Hashable>(
        _ existing: [CustomCircle], _ incoming: [CustomCircle], key: (CustomCircle) -> Key
    ) {
        let candidates = Dictionary(grouping: existing.indices) { key(existing[$0]) }
        for (key, indexes) in Dictionary(grouping: incoming.indices, by: { key(incoming[$0]) }) {
            guard indexes.count == 1, let match = candidates[key], match.count == 1 else { continue }
            pair(indexes[0], with: match[0])
        }
    }
}
