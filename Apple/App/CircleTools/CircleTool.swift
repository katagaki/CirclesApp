import SwiftUI

enum CircleTool: String, CaseIterable, Identifiable {
    case register
    case cuts
    case location

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .register: "CircleTools.Register"
        case .cuts: "CircleTools.Cuts"
        case .location: "CircleTools.Location"
        }
    }

    var icon: Image {
        switch self {
        case .register: Image("BoothRegister")
        case .cuts: Image("CircleCut")
        case .location: Image(systemName: "mappin.and.ellipse")
        }
    }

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
