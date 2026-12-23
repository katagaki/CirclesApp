import CoreGraphics
import Foundation

struct MapArea: Identifiable, Hashable, Sendable {

    struct Origin: Hashable, Sendable {
        var blockID: Int?
        var blockName: String
        var spaceNumber: Int
        var code: String
        var name: String
    }

    var id = UUID()
    var rect: CGRect
    var code: String = ""
    var name: String = ""
    var layoutTypeRaw: Int = 0
    var origin: Origin?
    var isUncertain: Bool = false
    var isChecked: Bool = false

    var needsCheck: Bool {
        !isChecked && (isUncertain || (code.isEmpty && name.isEmpty))
    }

    var keepsOrigin: Bool {
        guard let origin else { return false }
        return code == origin.code && (!code.isEmpty || name == origin.name)
    }

    var identifier: (blockName: String, spaceNumber: Int)? {
        if let origin, keepsOrigin { return (origin.blockName, origin.spaceNumber) }
        let code = code.precomposedStringWithCompatibilityMapping.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if code.isEmpty { return name.isEmpty ? nil : (name, 0) }
        let digits = code.reversed().prefix { $0.isASCII && $0.isNumber }.count
        if let number = Int(code.suffix(digits)), number > 0 {
            return (String(code.dropLast(digits)), number)
        }
        return (code, 0)
    }
}

extension MapArea {

    init(cell: DetectedCell) {
        let name = cell.name ?? ""
        self.init(rect: cell.rect, name: name, layoutTypeRaw: cell.layout.rawValue)
        isChecked = cell.isChecked
        isUncertain = cell.isUncertain
        guard let number = cell.spaceNumber else { return }
        if let block = cell.blockName, block != "?" {
            code = number == 0 && block == name ? "" : Self.code(block: block, number: number)
            origin = Origin(blockName: block, spaceNumber: number, code: code, name: name)
        } else {
            code = Self.code(block: "", number: number)
            isUncertain = true
        }
    }

    init(space: CustomMapSpace, defaultSize: Int) {
        let name = space.name ?? ""
        let isUnknown = space.blockName == "?" || (space.spaceNumber == 0 && space.blockName == name)
        let code = isUnknown ? "" : Self.code(block: space.blockName, number: space.spaceNumber)
        self.init(
            rect: CGRect(
                x: space.x, y: space.y,
                width: space.width ?? defaultSize, height: space.height ?? defaultSize
            ),
            code: code,
            name: name,
            layoutTypeRaw: space.layoutTypeRaw,
            origin: Origin(
                blockID: space.blockID, blockName: space.blockName, spaceNumber: space.spaceNumber,
                code: code, name: name
            )
        )
    }

    func cell(id: Int) -> DetectedCell {
        var cell = DetectedCell(id: id, rect: rect)
        cell.layout = SpaceLayoutType(rawValue: layoutTypeRaw) ?? .unknown
        cell.isChecked = isChecked
        cell.isUncertain = isUncertain
        cell.blockName = identifier?.blockName
        cell.spaceNumber = identifier?.spaceNumber
        cell.name = name.isEmpty ? nil : name
        return cell
    }

    static func code(block: String, number: Int) -> String {
        number == 0 ? block : "\(block)\(String(format: "%02d", number))"
    }
}
