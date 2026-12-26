import Foundation

nonisolated struct EditorDocument: Sendable {
    var id: UUID = UUID()
    var circleName: String = ""
    var template: CircleCutTemplate = .templateA
    var bleedOption: BleedOption = .none
    var backgroundColor: CodableColor?
    var backgroundImage: ImageElement?
    var layers: [CanvasLayer] = []
    var spaceNumber: SpaceNumberInfo = SpaceNumberInfo()
    var exportSettings: ExportSettings = ExportSettings()
    var hasUnreadableLayers: Bool = false
}
