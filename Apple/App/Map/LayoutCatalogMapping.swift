import AXiS
import CoreGraphics

struct LayoutCatalogMapping: Hashable, Equatable, Sendable {
    var blockID: Int
    var spaceNumber: Int
    var positionX: Int
    var positionY: Int
    var layoutType: ComiketLayout.LayoutType

    func viewID() -> String {
        return "\(blockID),\(spaceNumber)"
    }

    static func == (lhs: LayoutCatalogMapping, rhs: LayoutCatalogMapping) -> Bool {
        return lhs.blockID == rhs.blockID && lhs.spaceNumber == rhs.spaceNumber
    }
}

nonisolated extension LayoutCatalogMapping {
    func ordered(_ webCatalogIDs: some Sequence<Int>, suffixes: [Int: Int]) -> [Int] {
        let sortedIDs = webCatalogIDs.sorted { (suffixes[$0] ?? 0) < (suffixes[$1] ?? 0) }
        switch layoutType {
        case .aOnBottom, .aOnRight: return sortedIDs.reversed()
        default: return sortedIDs
        }
    }

    func rect(index: Int, total: Int, cellSize: CGSize) -> CGRect {
        let baseX = CGFloat(positionX)
        let baseY = CGFloat(positionY)
        switch layoutType {
        case .aOnLeft, .aOnRight, .unknown:
            let width = cellSize.width / CGFloat(total)
            return CGRect(x: baseX + CGFloat(index) * width, y: baseY, width: width, height: cellSize.height)
        case .aOnTop, .aOnBottom:
            let height = cellSize.height / CGFloat(total)
            return CGRect(x: baseX, y: baseY + CGFloat(index) * height, width: cellSize.width, height: height)
        }
    }
}
