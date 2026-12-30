enum CircleTool: String, Identifiable {
    case register
    case cuts
    case location

    var id: String { rawValue }

    var shortcutType: String {
        switch self {
        case .register: "com.tsubuzaki.CiRCLES.openRegister"
        case .cuts: "com.tsubuzaki.CiRCLES.openCuts"
        case .location: "com.tsubuzaki.CiRCLES.openLocation"
        }
    }

    init?(shortcutType: String) {
        switch shortcutType {
        case CircleTool.register.shortcutType: self = .register
        case CircleTool.cuts.shortcutType: self = .cuts
        case CircleTool.location.shortcutType: self = .location
        default: return nil
        }
    }
}
