package com.tsubuzaki.circlesgo.customevents

import android.net.Uri
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.auth.Authenticator
import com.tsubuzaki.circlesgo.customevents.sharing.MapLinkAddress
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapImport
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapWriter
import com.tsubuzaki.circlesgo.state.Unifier
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class SharedMapImportTest {

    private val relay = TestRelay()
    private val store = CustomEventStore(context)
    private val sharer = otherDevice()
    private val address = MapLinkAddress(MapLinkAddress.newID(), MapLinkAddress.newKey())
    private val root = workingDirectory()

    private fun import(request: SharedMapImportRequest) =
        SharedMapImport(request, store, relay.client, root) { null }

    private suspend fun serveLink() {
        val event = sharer.importEvent("Fes")
        relay.status = 200
        relay.body = address.seal(SharedMapWriter(event, sharer.mapImagesDir, sharer.cutImagesDir).write(true))
    }

    @After
    fun close() = relay.close()

    @Test
    fun nothingIsSavedUntilTheUserImports() = runBlocking {
        serveLink()
        val import = import(SharedMapImportRequest.MapLink(address))
        import.load()
        assertEquals("Fes", import.name)
        assertTrue(store.events.value.isEmpty())
        import.discard()
        assertTrue(root.list().orEmpty().isEmpty())
        assertFalse(Authenticator(context).isUsingWithoutAccount.value)
    }

    @Test
    fun anExpiredLinkCanOnlyBeRetried() = runBlocking {
        relay.answer(404, """{"c":"unknown"}""")
        val import = import(SharedMapImportRequest.MapLink(address))
        import.load()
        assertEquals(R.string.custom_events_error_link_not_found, import.error)
        assertFalse(import.canImport(null))
        assertFalse(import.import())
        assertTrue(store.events.value.isEmpty())
        serveLink()
        import.load()
        assertNull(import.error)
        assertTrue(import.import())
        assertEquals(1, CustomEventStore(context).events.value.size)
    }

    @Test
    fun anEventTheUserHasNeedsAnExplicitChoice() = runBlocking {
        serveLink()
        val request = SharedMapImportRequest.MapLink(address)
        import(request).apply { load() }.import()
        val again = import(request).apply { load() }
        val existing = again.existing
        assertNotNull(existing)
        assertNull(again.choice)
        assertFalse(again.canImport(existing))
        assertFalse(again.import())
        again.choice = SharedMapImport.Choice.UPDATE
        assertTrue(again.import())
        assertEquals(1, store.events.value.size)
        val copy = import(request).apply { load() }
        copy.choice = SharedMapImport.Choice.NEW_EVENT
        assertTrue(copy.import())
        assertEquals(2, store.events.value.size)
    }

    @Test
    fun aGalleryListingIsMatchedWithMapsAlreadyImported() = runBlocking {
        val event = store.importEvent("Fes")
        relay.status = 200
        relay.body = SharedMapWriter(event, store.mapImagesDir, store.cutImagesDir)
            .writeGalleryListing("https://example.com", "2027-05-03")
        val import = import(SharedMapImportRequest.Gallery("a".repeat(32)))
        import.load()
        assertEquals(1, import.matchedCount)
        assertTrue(import.shared!!.isComplete)
        assertEquals(event.id, import.existing!!.id)
    }

    @Test
    fun anUnreadableFileIsReported() = runBlocking {
        val import = import(SharedMapImportRequest.FileUri(Uri.parse("content://missing")))
        import.load()
        assertEquals(R.string.custom_events_error_unreadable, import.error)
    }

    @Test
    fun closingAnOldRequestKeepsTheNewOne() {
        val unifier = Unifier()
        val first = SharedMapImportRequest.MapLink(address)
        val second = SharedMapImportRequest.Gallery("a".repeat(32))
        unifier.requestSharedMapImport(first)
        unifier.requestSharedMapImport(second)
        unifier.clearSharedMapImport(first)
        assertEquals(second, unifier.sharedMapImportRequest.value)
        unifier.clearSharedMapImport(second)
        assertNull(unifier.sharedMapImportRequest.value)
    }
}
