import Foundation

struct SpaceQuery: Equatable, Hashable, Sendable {
    let blockName: String
    let spaceNumber: Int
    let spaceNumberSuffix: Int?

    init?(_ term: String) {
        let pattern = /^([^\p{Nd}\s\-ー]{1,3})\s*(\d{1,3})\s*([a-c])?$/.ignoresCase()
        let normalized = CirclePlacement.normalize(term.trimmingCharacters(in: .whitespaces))
        guard let match = normalized.wholeMatch(of: pattern),
              let spaceNumber = Int(match.2) else { return nil }
        self.blockName = String(match.1)
        self.spaceNumber = spaceNumber
        switch match.3?.lowercased() {
        case "a": self.spaceNumberSuffix = 0
        case "b": self.spaceNumberSuffix = 1
        case "c": self.spaceNumberSuffix = 2
        default: self.spaceNumberSuffix = nil
        }
    }

    func blockNameCandidates() -> [String] {
        (0..<blockName.count).map { String(blockName.dropFirst($0)) }
    }
}
