package com.tsubuzaki.circlesgo.wayfinding

import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuyItem
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuyStatus
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class GuideBuysTest {
    @Test
    fun distinguishesAnEmptyStopFromOneWithNothingLeftToPay() {
        val empty = GuideBuys(
            circleID = 1,
            ownItems = listOf(BuysCache.BuyItem(name = " ", cost = 700)),
            sharedItems = listOf(shared("Book", 500, circleID = 2)),
            actorPid = 5
        )
        val finished = GuideBuys(
            circleID = 1,
            ownItems = listOf(BuysCache.BuyItem(name = "Book", cost = 700, status = BuysCache.STATUS_BOUGHT)),
            sharedItems = listOf(shared("Poster", 500, status = SharedBuyStatus.CANCELLED)),
            actorPid = 5
        )

        assertTrue(empty.isEmpty)
        assertFalse(finished.isEmpty)
        assertTrue(finished.previewItems.isEmpty())
        assertEquals(0L, finished.totalNeeded)
    }

    @Test
    fun addsPricesWithoutWrappingAtTheIntLimit() {
        val buys = GuideBuys(
            circleID = 1,
            ownItems = listOf(BuysCache.BuyItem(name = "Book", cost = Int.MAX_VALUE)),
            sharedItems = listOf(shared("Poster", 500)),
            actorPid = 5
        )

        assertEquals(Int.MAX_VALUE.toLong() + 500, buys.totalNeeded)
    }

    @Test
    fun countsOnlyPendingItemsAtThisStopThatICanBuy() {
        val buys = GuideBuys(
            circleID = 1,
            ownItems = listOf(
                BuysCache.BuyItem(name = "Book", cost = 700),
                BuysCache.BuyItem(name = "   ", cost = 100),
                BuysCache.BuyItem(name = "Card", cost = 200, status = BuysCache.STATUS_BOUGHT),
                BuysCache.BuyItem(name = "Print", cost = 300, status = BuysCache.STATUS_CANCELLED)
            ),
            sharedItems = listOf(
                shared("Badge", 400, assignee = 5),
                shared("Poster", 500),
                shared("Stand", 900, assignee = 6),
                shared("Bag", 600, status = SharedBuyStatus.BOUGHT),
                shared("Sticker", 100, status = SharedBuyStatus.CANCELLED),
                shared("Album", 800, circleID = 2)
            ),
            actorPid = 5
        )

        assertEquals(1600L, buys.totalNeeded)
        assertEquals(listOf("Book", "Badge", "Poster"), buys.previewItems.map { it.name })
        assertEquals(listOf(700, 400, 500), buys.previewItems.map { it.cost })
        assertEquals(listOf("Book", "Card", "Print"), buys.ownItems.map { it.name })
        assertEquals(listOf("Badge", "Poster", "Stand", "Bag", "Sticker"), buys.sharedItems.map { it.name })
    }

    @Test
    fun summarizesTheRestWithoutLosingDuplicateNamesOrOverflowing() {
        val buys = GuideBuys(
            circleID = 1,
            ownItems = listOf(
                BuysCache.BuyItem(name = "Book", cost = 700),
                BuysCache.BuyItem(name = "Book", cost = 500)
            ),
            sharedItems = listOf(shared("Badge", Int.MAX_VALUE), shared("Print", 300, assignee = 5)),
            actorPid = 5
        )

        assertEquals(listOf(700, 500), buys.previewItems.map { it.cost })
        assertEquals(2, buys.additionalCount)
        assertEquals(Int.MAX_VALUE.toLong() + 300, buys.additionalCost)
        assertEquals(buys.additionalCost + 1200, buys.totalNeeded)
    }

    @Test
    fun recalculatesWhenStatusOrAssignmentChangesAtABooth() {
        val booth = BuysCache.corporateEntryID(1)
        val item = shared("Set", 1200, circleID = booth)
        fun total(current: SharedBuyItem) =
            GuideBuys(booth, emptyList(), listOf(current, shared("Book", 700)), 5).totalNeeded

        assertEquals(1200L, total(item))
        assertEquals(0L, total(item.copy(assignee = 6)))
        assertEquals(0L, total(item.copy(assignee = 5, status = SharedBuyStatus.BOUGHT)))
        assertEquals(1200L, total(item.copy(assignee = 5)))
    }

    private fun shared(
        name: String, cost: Int, circleID: Int = 1, assignee: Int? = null, status: Int = SharedBuyStatus.PENDING
    ) = SharedBuyItem(name, circleID, name, cost, status, assignee, isRemoved = false, lastTouchedBy = 5)
}
