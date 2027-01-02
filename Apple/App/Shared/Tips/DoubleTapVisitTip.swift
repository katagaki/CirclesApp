import Foundation
import TipKit

struct DoubleTapVisitTip: Tip {
    @Parameter(.transient) static var mapGuideDismissedAtLaunch: Bool = false

    var rules: [Rule] {
        #Rule(Self.$mapGuideDismissedAtLaunch) { $0 }
    }

    var title: Text {
        Text("Tip.DoubleTapVisit.Title")
    }
    var message: Text? {
        Text("Tip.DoubleTapVisit.Description")
    }
    var image: Image? {
        Image(systemName: "hand.tap.fill")
    }
}
