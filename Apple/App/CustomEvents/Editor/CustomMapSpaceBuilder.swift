import AXiS
import CoreGraphics
import Foundation

struct CustomMapSpaceBuilder {

    private(set) var spaces: [CustomMapSpace] = []
    private(set) var nextBlockID: Int
    private var blockIDs: [String: Int] = [:]
    private var usedIDs: Set<String> = []

    init(nextBlockID: Int, existing: [CustomMapSpace] = []) {
        self.nextBlockID = nextBlockID
        for space in existing where blockIDs[space.blockName] == nil {
            blockIDs[space.blockName] = space.blockID
        }
    }

    @discardableResult
    mutating func add(
        rect: CGRect, blockID fixedBlockID: Int? = nil, blockName: String,
        spaceNumber: Int, name: String?, layoutTypeRaw: Int
    ) -> CustomMapSpace {
        var blockID = fixedBlockID ?? self.blockID(for: blockName)
        var spaceNumber = spaceNumber
        while usedIDs.contains("\(blockID)-\(spaceNumber)") {
            if spaceNumber == 0 {
                blockID = newBlockID()
            } else {
                spaceNumber += 1
            }
        }
        let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let space = CustomMapSpace(
            blockID: blockID,
            blockName: blockName,
            spaceNumber: spaceNumber,
            name: trimmedName.isEmpty ? nil : trimmedName,
            x: Int(rect.minX.rounded()),
            y: Int(rect.minY.rounded()),
            width: max(6, Int(rect.width.rounded())),
            height: max(6, Int(rect.height.rounded())),
            layoutTypeRaw: layoutTypeRaw > 0 ? layoutTypeRaw : ComiketLayout.LayoutType.aOnLeft.rawValue
        )
        usedIDs.insert(space.id)
        spaces.append(space)
        return space
    }

    private mutating func blockID(for name: String) -> Int {
        if let existing = blockIDs[name] { return existing }
        let id = newBlockID()
        blockIDs[name] = id
        return id
    }

    private mutating func newBlockID() -> Int {
        defer { nextBlockID += 1 }
        return nextBlockID
    }
}
