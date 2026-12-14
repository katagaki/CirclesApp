enum CircleTool: String, Identifiable {
    case register
    case cuts

    var id: String { rawValue }

    var shortcutType: String {
        switch self {
        case .register: "com.tsubuzaki.CiRCLES.openRegister"
        case .cuts: "com.tsubuzaki.CiRCLES.openCuts"
        }
    }

    init?(shortcutType: String) {
        switch shortcutType {
        case CircleTool.register.shortcutType: self = .register
        case CircleTool.cuts.shortcutType: self = .cuts
        default: return nil
        }
    }
}
