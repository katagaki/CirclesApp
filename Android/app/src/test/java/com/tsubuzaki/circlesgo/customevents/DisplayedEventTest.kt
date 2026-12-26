package com.tsubuzaki.circlesgo.customevents

import android.content.Context
import com.tsubuzaki.circlesgo.data.local.AttachmentsCache
import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.data.local.VisitEntryCache
import com.tsubuzaki.circlesgo.state.Events
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class DisplayedEventTest {

    @Test
    fun eachEventKeepsItsOwnPurchasesVisitsAndAttachments() = runBlocking {
        context.getSharedPreferences("circles", Context.MODE_PRIVATE)
        val events = Events(context)
        val catalogNumber = events.activeEventNumber
        val store = CustomEventStore(context)
        val buys = BuysCache(context)
        val visits = VisitEntryCache(context)
        val attachments = AttachmentsCache(context)

        val first = store.importEvent("First")
        val second = store.importEvent("Second")
        val firstID = store.addCircle(first, "Circle").id
        val secondID = store.addCircle(second, "Circle").id
        assertEquals(firstID, secondID)

        fun counts() = listOf(
            buys.entry(firstID, events.displayedEventNumber)?.items.orEmpty().size,
            visits.all().count { it.eventNumber == events.displayedEventNumber && it.circleID == firstID },
            attachments.attachments(events.displayedEventNumber, firstID).size
        )

        events.displayCustomEvent(first.eventNumber)
        buys.addItem(firstID, events.displayedEventNumber, BuysCache.BuyItem(name = "Book"))
        visits.insert(VisitEntryCache.VisitEntry(events.displayedEventNumber, firstID, 1))
        attachments.add(events.displayedEventNumber, firstID, image())
        assertEquals(listOf(1, 1, 1), counts())

        events.displayCustomEvent(second.eventNumber)
        assertEquals(listOf(0, 0, 0), counts())

        events.displayCatalog()
        assertEquals(catalogNumber, events.displayedEventNumber)
        assertEquals(listOf(0, 0, 0), counts())

        events.displayCustomEvent(first.eventNumber)
        assertEquals(listOf(1, 1, 1), counts())
        assertEquals(catalogNumber, events.activeEventNumber)
        assertEquals(catalogNumber, Events(context).displayedEventNumber)
    }
}
