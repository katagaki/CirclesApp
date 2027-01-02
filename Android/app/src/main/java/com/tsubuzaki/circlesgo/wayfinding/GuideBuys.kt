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
    data class PendingItem(val name: String, val cost: Int)

    val ownItems = ownItems.filter { it.name.isNotBlank() }.sortedBy { it.sortOrder }
    val sharedItems = sharedItems.filter { it.circleId == circleID }
    val isEmpty = this.ownItems.isEmpty() && this.sharedItems.isEmpty()
    val previewItems: List<PendingItem>
    val additionalCount: Int
    val additionalCost: Long get() = totalNeeded - previewItems.sumOf { it.cost.toLong() }
    val totalNeeded: Long

    init {
        val pendingItems = this.ownItems.mapNotNull {
            if (it.status == BuysCache.STATUS_PENDING) PendingItem(it.name, it.cost) else null
        } + this.sharedItems.mapNotNull {
            if (it.isPendingForGuide(actorPid)) PendingItem(it.name, it.cost) else null
        }
        previewItems = if (pendingItems.size > 3) pendingItems.take(2) else pendingItems
        additionalCount = pendingItems.size - previewItems.size
        totalNeeded = pendingItems.sumOf { it.cost.toLong() }
    }
}

internal fun SharedBuyItem.isPendingForGuide(actorPid: Int?): Boolean =
    status == SharedBuyStatus.PENDING && (assignee == null || assignee == actorPid)
