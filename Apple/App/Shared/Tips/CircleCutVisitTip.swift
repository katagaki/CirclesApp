import Foundation
import TipKit

struct CircleCutVisitTip: Tip {
    let canSwitchCuts: Bool

    var title: Text {
        Text("Tip.CircleCutVisit.Title")
    }

    var message: Text? {
        if canSwitchCuts {
            Text("Tip.CircleCutVisit.SwitchCuts")
        } else {
            Text("Tip.CircleCutVisit.Description")
        }
    }

    var image: Image? {
        Image(systemName: "hand.tap.fill")
    }
}
