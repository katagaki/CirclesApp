enum BlueArchiveHalo: String, CaseIterable {
    case hoshino = "Hoshino"
    case kayoko = "Kayoko"
    case kazusa = "Kazusa"
    case kei = "Kei"
    case kanoe = "Kanoe"
    case kisaki = "Kisaki"
    case wakamo = "Wakamo"
    case miyako = "Miyako"
    case cherino = "Cherino"
    case saori = "Saori"

    var imageName: String {
        "Halo.\(rawValue)"
    }

    static func random() -> BlueArchiveHalo {
        allCases.randomElement() ?? .hoshino
    }
}
