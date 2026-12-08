enum BlueArchiveHalo: String, CaseIterable {
    case hoshino = "Hoshino"
    case hina = "Hina"
    case mika = "Mika"
    case yuuka = "Yuuka"
    case kayoko = "Kayoko"
    case aru = "Aru"
    case kazusa = "Kazusa"
    case shiroko = "Shiroko"
    case marie = "Marie"
    case azusa = "Azusa"

    var imageName: String {
        "Halo.\(rawValue)"
    }

    static func random() -> BlueArchiveHalo {
        allCases.randomElement() ?? .hoshino
    }
}
