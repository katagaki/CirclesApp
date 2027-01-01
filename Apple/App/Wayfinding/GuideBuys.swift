import AXiS
import Foundation
import ORBiT

struct GuideBuys {
    struct PendingItem {
        let name: String
        let cost: Int
    }

    let ownItems: [BuyItem]
    let sharedItems: [SharedBuyItem]
    let previewItems: [PendingItem]
    let additionalCount: Int
    let totalNeeded: Decimal

    var isEmpty: Bool { ownItems.isEmpty && sharedItems.isEmpty }

    var additionalCost: Decimal {
        previewItems.reduce(totalNeeded) { $0 - Decimal($1.cost) }
    }

    init(circleID: Int, ownItems: [BuyItem], sharedItems: [SharedBuyItem], actorPID: Int) {
        self.ownItems = ownItems.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        self.sharedItems = sharedItems.filter { $0.circleID == circleID }
        let pendingItems: [PendingItem] = self.ownItems.compactMap { item in
            guard item.status == .pending else { return nil }
            return PendingItem(name: item.name, cost: item.cost)
        } + self.sharedItems.compactMap { item in
            guard item.isPendingForGuide(actorPID: actorPID) else { return nil }
            return PendingItem(name: item.name, cost: item.cost)
        }
        previewItems = pendingItems.count > 3 ? Array(pendingItems.prefix(2)) : pendingItems
        additionalCount = pendingItems.count - previewItems.count
        totalNeeded = pendingItems.reduce(Decimal.zero) { $0 + Decimal($1.cost) }
    }
}

extension SharedBuyItem {
    func isPendingForGuide(actorPID: Int) -> Bool {
        status == .pending && (assignee == nil || assignee == actorPID)
    }
}
