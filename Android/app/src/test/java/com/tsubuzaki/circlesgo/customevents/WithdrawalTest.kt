package com.tsubuzaki.circlesgo.customevents

import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.sharing.EventSharing
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.time.LocalDate

@RunWith(RobolectricTestRunner::class)
class WithdrawalTest {

    private val relay = TestRelay()
    private val store = CustomEventStore(context)
    private val event = runBlocking { store.importEvent("Fes") }
    private val sharing = EventSharing(event.id, store, relay.client)

    private fun saved() = CustomEventStore(context).events.value.singleOrNull { it.id == event.id }

    private suspend fun share() {
        relay.answer(204)
        sharing.uploadLink(includesCircles = false)
        sharing.publish("https://example.com", LocalDate.parse("2027-05-03"))
        assertNotNull(saved()!!.sharedLink)
        assertNotNull(saved()!!.galleryEntry)
    }

    @After
    fun close() = relay.close()

    @Test
    fun aFailedRemovalKeepsTheRecordsSoItCanBeRetried() = runBlocking {
        share()
        val shared = saved()
        for ((status, body) in listOf(403 to "", 429 to "", 503 to "", 404 to "not found", 404 to """{"c":"route"}""")) {
            relay.answer(status, body)
            sharing.removeLink()
            assertNotNull("$status $body", sharing.error)
            sharing.withdraw()
            assertNotNull("$status $body", sharing.error)
            assertEquals("$status $body", shared, saved())
        }
        relay.close()
        sharing.removeLink()
        sharing.withdraw()
        assertEquals(R.string.custom_events_error_link_unavailable, sharing.error)
        assertEquals(shared, saved())
    }

    @Test
    fun aConfirmedRemovalClearsTheRecords() = runBlocking {
        for ((status, body) in listOf(204 to "", 404 to """{"c":"unknown"}""")) {
            share()
            relay.answer(status, body)
            sharing.removeLink()
            assertNull(sharing.error)
            assertNull(saved()!!.sharedLink)
            assertNotNull(saved()!!.galleryEntry)
            sharing.withdraw()
            assertNull(saved()!!.galleryEntry)
        }
    }

    @Test
    fun anEventIsDeletedOnlyAfterItsCopiesAreOffline() = runBlocking {
        share()
        val deletion = EventDeletion(event.id, store, relay.client)
        relay.answer(503)
        deletion.delete()
        assertEquals(EventDeletion.Step.WITHDRAW_FAILED, deletion.step)
        assertNotNull(saved()!!.sharedLink)
        relay.answer(204)
        relay.requests.clear()
        deletion.delete()
        assertEquals(EventDeletion.Step.DONE, deletion.step)
        assertNull(saved())
        assertEquals(listOf("DELETE /m", "DELETE /g"), relay.requests.map { it.first.substringBeforeLast('/') })
    }

    @Test
    fun anEventCanBeDeletedWithItsCopiesLeftOnline() = runBlocking {
        share()
        relay.answer(503)
        val deletion = EventDeletion(event.id, store, relay.client)
        deletion.delete()
        deletion.delete(leavesSharedCopies = true)
        assertEquals(EventDeletion.Step.DONE, deletion.step)
        assertNull(saved())
    }

    @Test
    fun aStatusThatCannotBeReadKeepsTheEntry() = runBlocking {
        share()
        relay.answer(503)
        sharing.refreshGalleryStatus()
        assertEquals("pending", saved()!!.galleryEntry!!.status)
        relay.answer(200, """{"status":"approved","isListed":true}""")
        sharing.refreshGalleryStatus()
        assertEquals("approved", saved()!!.galleryEntry!!.status)
        relay.answer(404, """{"c":"unknown"}""")
        sharing.refreshGalleryStatus()
        assertNull(saved()!!.galleryEntry)
    }

    @Test
    fun updatingALinkKeepsItsAddress() = runBlocking {
        share()
        val link = saved()!!.sharedLink!!
        sharing.uploadLink(includesCircles = true)
        val updated = saved()!!.sharedLink!!
        assertEquals(link.copy(expiresAtMillis = updated.expiresAtMillis), updated)
        assertTrue(sharing.linkURL(saved()!!)!!.endsWith("/m/${link.id}#${link.keyBase64}"))
    }
}
