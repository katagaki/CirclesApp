import AXiS
import Foundation

struct CircleLocationMap: Sendable {
    struct Space: Sendable {
        let layout: LayoutCatalogMapping
        let block: String
        let size: CGSize

        var rect: CGRect {
            layout.rect(index: 0, total: 1, cellSize: size)
        }
    }

    let spaces: [Space]
    let target: Space
    let highlight: CGRect
    var entrance: CGPoint?

    var center: CGPoint { CGPoint(x: target.rect.midX, y: target.rect.midY) }

    init?(spaces: [Space], circle: CircleSummary, suffixes: [Int], isCustom: Bool) {
        guard let target = spaces.first(where: {
            $0.layout.blockID == circle.blockID && $0.layout.spaceNumber == circle.spaceNumber
        }), !target.rect.isEmpty else { return nil }
        self.spaces = spaces
        self.target = target
        let suffix = circle.spaceNumberSuffix
        guard (0...2).contains(suffix) else {
            highlight = target.rect
            return
        }
        let last = suffixes.lazy.filter { (0...2).contains($0) }.max() ?? suffix
        let count = max(isCustom ? 2 : 1, last + 1, suffix + 1)
        let index = target.layout.layoutType == .aOnRight || target.layout.layoutType == .aOnBottom
            ? count - 1 - suffix : suffix
        highlight = target.layout.rect(index: index, total: count, cellSize: target.size)
    }
}
