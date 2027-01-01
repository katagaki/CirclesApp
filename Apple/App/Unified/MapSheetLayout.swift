import SwiftUI

struct MapSheetLayout {
    enum Tabs {
        case labels, icons, menu
    }

    static let barHeight: CGFloat = 88
    static let readingHeight: CGFloat = 360
    static let bar = PresentationDetent.height(barHeight)
    static let reading = PresentationDetent.height(readingHeight)
    static let buttonSize: CGFloat = 44

    var width: CGFloat = 540
    var clockWidth: CGFloat = 76

    static func preferredWidth(in window: CGFloat) -> CGFloat {
        let margin: CGFloat = window < 710 ? 16 : 56
        return min(720, max(0, window - 2 * margin))
    }

    func tabs(collapsed: Bool, selection: UnifiedPath?) -> Tabs {
        if collapsed {
            let needsActions = selection == .favorites || selection == .buys
            return needsActions && width < 626 ? .icons : .labels
        }
        let available = width - clockWidth
        if available < 536 { return .menu }
        if available < 633 { return .icons }
        return .labels
    }
}
