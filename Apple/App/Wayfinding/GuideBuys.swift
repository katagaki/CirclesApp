import AXiS
import Foundation
import ORBiT

struct GuideBuys {
    let ownItems: [BuyItem]
    let sharedItems: [SharedBuyItem]
    let totalNeeded: Decimal

    var isEmpty: Bool { ownItems.isEmpty && sharedItems.isEmpty }

    init(circleID: Int, ownItems: [BuyItem], sharedItems: [SharedBuyItem], actorPID: Int) {
        self.ownItems = ownItems.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        self.sharedItems = sharedItems.filter { $0.circleID == circleID }
        let ownCost = self.ownItems.lazy
            .filter { $0.status == .pending }
            .reduce(Decimal.zero) { $0 + Decimal($1.cost) }
        let sharedCost = self.sharedItems.lazy
            .filter { $0.isPendingForGuide(actorPID: actorPID) }
            .reduce(Decimal.zero) { $0 + Decimal($1.cost) }
        totalNeeded = ownCost + sharedCost
    }
}

extension SharedBuyItem {
    func isPendingForGuide(actorPID: Int) -> Bool {
        status == .pending && (assignee == nil || assignee == actorPID)
    }
}
