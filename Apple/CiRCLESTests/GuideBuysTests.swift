import AXiS
import Foundation
import Testing
@testable import CiRCLES
@testable import ORBiT

struct GuideBuysTests {
    @Test func distinguishesAnEmptyStopFromOneWithNothingLeftToPay() {
        let empty = GuideBuys(
            circleID: 1, ownItems: [BuyItem(name: " ", cost: 700)],
            sharedItems: [shared("Book", cost: 500, circleID: 2)], actorPID: 5
        )
        let finished = GuideBuys(
            circleID: 1, ownItems: [BuyItem(name: "Book", cost: 700, status: .bought)],
            sharedItems: [shared("Poster", cost: 500, status: .cancelled)], actorPID: 5
        )

        #expect(empty.isEmpty)
        #expect(!finished.isEmpty)
        #expect(finished.previewItems.isEmpty)
        #expect(finished.totalNeeded == 0)
    }

    @Test func addsPricesBeyondTheIntLimit() {
        let buys = GuideBuys(
            circleID: 1, ownItems: [BuyItem(name: "Book", cost: Int.max)],
            sharedItems: [shared("Poster", cost: 500)], actorPID: 5
        )

        #expect(buys.totalNeeded == Decimal(Int.max) + 500)
    }

    @Test func countsOnlyPendingItemsAtThisStopThatICanBuy() {
        let buys = GuideBuys(
            circleID: 1,
            ownItems: [
                BuyItem(name: "Book", cost: 700),
                BuyItem(name: "   ", cost: 100),
                BuyItem(name: "Card", cost: 200, status: .bought),
                BuyItem(name: "Print", cost: 300, status: .cancelled)
            ],
            sharedItems: [
                shared("Badge", cost: 400, assignee: 5),
                shared("Poster", cost: 500),
                shared("Stand", cost: 900, assignee: 6),
                shared("Bag", cost: 600, status: .bought),
                shared("Sticker", cost: 100, status: .cancelled),
                shared("Album", cost: 800, circleID: 2)
            ],
            actorPID: 5
        )

        #expect(buys.totalNeeded == 1600)
        #expect(buys.previewItems.map(\.name) == ["Book", "Badge", "Poster"])
        #expect(buys.previewItems.map(\.cost) == [700, 400, 500])
        #expect(buys.ownItems.map(\.name) == ["Book", "Card", "Print"])
        #expect(buys.sharedItems.map(\.name) == ["Badge", "Poster", "Stand", "Bag", "Sticker"])
    }

    @Test func summarizesTheRestWithoutLosingDuplicateNamesOrOverflowing() {
        let buys = GuideBuys(
            circleID: 1,
            ownItems: [BuyItem(name: "Book", cost: 700), BuyItem(name: "Book", cost: 500)],
            sharedItems: [shared("Badge", cost: Int.max), shared("Print", cost: 300, assignee: 5)],
            actorPID: 5
        )

        #expect(buys.previewItems.map(\.cost) == [700, 500])
        #expect(buys.additionalCount == 2)
        #expect(buys.additionalCost == Decimal(Int.max) + 300)
        #expect(buys.totalNeeded == buys.additionalCost + 1200)
    }

    @Test func recalculatesWhenStatusOrAssignmentChangesAtABooth() {
        let booth = BuysDatabase.corporateEntryID(for: 1)
        var item = shared("Set", cost: 1200, circleID: booth)
        func total() -> Decimal {
            GuideBuys(
                circleID: booth, ownItems: [], sharedItems: [item, shared("Book", cost: 700)], actorPID: 5
            ).totalNeeded
        }

        #expect(total() == 1200)
        item.assignee = 6
        #expect(total() == 0)
        item.assignee = 5
        item.rawStatus = SharedBuyStatus.bought.rawValue
        #expect(total() == 0)
        item.rawStatus = SharedBuyStatus.pending.rawValue
        #expect(total() == 1200)
    }

    private func shared(
        _ name: String, cost: Int, circleID: Int = 1, assignee: Int? = nil, status: SharedBuyStatus = .pending
    ) -> SharedBuyItem {
        SharedBuyItem(
            id: name, circleID: circleID, name: name, cost: cost, rawStatus: status.rawValue,
            assignee: assignee, isRemoved: false, lastTouchedBy: 5, imageID: nil
        )
    }
}
