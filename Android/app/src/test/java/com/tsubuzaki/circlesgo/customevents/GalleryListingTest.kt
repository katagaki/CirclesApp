package com.tsubuzaki.circlesgo.customevents

import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapPackage
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapWriter
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class GalleryListingTest {

    private val store = CustomEventStore(context)

    private fun listing(event: CustomEvent, date: String) = runBlocking {
        SharedMapWriter(event, store.mapImagesDir, store.cutImagesDir)
            .writeGalleryListing(" https://example.com/map ", date).decodeToString()
    }

    /** `gallery-listing.json` is also sent to the relay by its own tests. */
    @Test
    fun matchesTheListingTheRelayIsTestedWith() = runBlocking {
        val named = CustomMapSpaceBuilder(2).add(MapRect(60f, 100f, 120f, 50f), null, "", 0, "Main Stage", 1)
        val unnamed = CustomMapSpaceBuilder(1).add(MapRect(10f, 20f, 40f, 40f), null, "A", 1, " ", 1)
        val unsized = CustomMapSpace(3, "B", 1, x = 200, y = 20)
        val event = store.importEvent("Fes", page(spaces = listOf(unnamed, named, unsized)))
        store.addCircle(event, "Secret", memo = "private")
        val text = listing(
            store.event(event.id).copy(shareID = "2d0ff6de-44c4-4d0c-9a2f-0a2b6a3f1c11"),
            "2027-05-03"
        )
        assertFalse(text.contains("null"))
        assertFalse(text.contains("Secret"))
        assertEquals(javaClass.getResource("/gallery-listing.json")!!.readText().trim(), text)
    }

    @Test
    fun theChosenDateMovesEveryDayTogether() = runBlocking {
        val event = store.importEvent(
            "Two Days",
            page(day = 1, date = "2026-12-26"),
            page(day = 3, date = "2026-12-28", name = "Other")
        )
        val manifest = SharedMapPackage.manifest(listing(event, "2027-05-03"))
        assertEquals("2027-05-03", manifest.eventDate)
        assertEquals("https://example.com/map", manifest.source)
        assertEquals(listOf(1 to "2027-05-03", 3 to "2027-05-05"), manifest.days.map { it.id to it.date })
        assertEquals(listOf(1, 3), manifest.maps.map { it.dayID })
    }
}
