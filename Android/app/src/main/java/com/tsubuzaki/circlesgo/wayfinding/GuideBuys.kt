package com.tsubuzaki.circlesgo.wayfinding

import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuyItem
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuyStatus

internal class GuideBuys(
    val circleID: Int,
    ownItems: List<BuysCache.BuyItem>,
    sharedItems: List<SharedBuyItem>,
    actorPid: Int?
) {
    val ownItems = ownItems.filter { it.name.isNotBlank() }.sortedBy { it.sortOrder }
    val sharedItems = sharedItems.filter { it.circleId == circleID }
    val isEmpty = this.ownItems.isEmpty() && this.sharedItems.isEmpty()
    val totalNeeded = this.ownItems.sumOf { if (it.status == BuysCache.STATUS_PENDING) it.cost.toLong() else 0L } +
        this.sharedItems.sumOf { if (it.isPendingForGuide(actorPid)) it.cost.toLong() else 0L }
}

internal fun SharedBuyItem.isPendingForGuide(actorPid: Int?): Boolean =
    status == SharedBuyStatus.PENDING && (assignee == null || assignee == actorPid)
