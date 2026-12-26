package com.tsubuzaki.circlesgo.customevents

import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapDestination
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapPackage
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapStatus
import com.tsubuzaki.circlesgo.customevents.sharing.GalleryMapMatcher
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapWriter
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.File

@RunWith(RobolectricTestRunner::class)
class SharedImportStoreTest {

    private val store = CustomEventStore(context)
    private val sharer = otherDevice()

    private val link = CustomEventLink("a".repeat(32), "k".repeat(22), "owner", Long.MAX_VALUE)
    private val entry = CustomEventGalleryEntry("b".repeat(32), "owner", source = "https://example.com")

    private fun reopened(id: String) = CustomEventStore(context).event(id)

    private suspend fun update(shared: SharedMapPackage, event: CustomEvent) = store.importSharedPackage(
        shared,
        SharedMapDestination.Update(event.id, SharedMapStatus.of(shared, store.event(event.id)))
    )

    private suspend fun imported(cut: Bitmap? = null): CustomEvent {
        val source = sharer.importEvent("Fes")
        sharer.addCircle(source, "Shared Circle", penName = "Pen", cut = cut)
        return store.importSharedPackage(sharer.shared(sharer.event(source.id)), SharedMapDestination.NewEvent)
    }

    private suspend fun annotated(sharedCut: Bitmap? = null): CustomEvent {
        val event = imported(sharedCut)
        val circle = event.circles.single()
        store.saveCircle(
            event.id, circle.id, 1, 1, circle.blockID, circle.blockName, circle.spaceNumber, circle.spaceNumberSuffix,
            circle.circleName, memo = "private", color = WebCatalogColor.fromValue(5), cutImage = image()
        )
        store.addCircle(event, "Mine", number = 2, memo = "my own")
        store.setSharedLink(event.id, link)
        store.setGalleryEntry(event.id, entry)
        return store.event(event.id)
    }

    private fun assertKept(before: CustomEvent, after: CustomEvent) {
        assertEquals(before.eventNumber, after.eventNumber)
        assertEquals(link, after.sharedLink)
        assertEquals(entry, after.galleryEntry)
        for (old in before.circles) {
            val new = after.circles.single { it.id == old.id }
            assertEquals(old.circleName, new.circleName)
            assertEquals(old.memo, new.memo)
            assertEquals(old.colorRawValue, new.colorRawValue)
            assertEquals(old.cutImageFilename, new.cutImageFilename)
            assertEquals(old.cutImageFilename != null, store.cutImage(new) != null)
        }
    }

    @Test
    fun updatingWithoutCirclesKeepsEverythingPrivate() = runBlocking {
        val before = annotated()
        update(sharer.shared(sharer.activeEvent!!, includesCircles = false), before)
        assertKept(before, reopened(before.id))
    }

    @Test
    fun updatingFollowsMovedBoothsAndKeepsLocalNotes() = runBlocking {
        val before = annotated()
        val source = sharer.activeEvent!!
        val map = source.maps.single()
        sharer.updateSpaces(source.id, map.id, map.spaces.map { space ->
            MapArea.fromSpace(space.copy(x = space.x + 100), map.spaceSize)
        })
        update(sharer.shared(sharer.activeEvent!!), before)
        val after = reopened(before.id)
        assertKept(before, after)
        assertEquals(before.revision!! + 1, after.revision)
        assertEquals(110, after.maps.single().spaces.first().x)
        assertEquals(2, after.circles.size)
    }

    private fun cutFile(circle: CustomCircle) = File(store.cutImagesDir, circle.cutImageFilename!!)

    @Test
    fun updatingKeepsAChosenCutWhenTheSenderAlsoHasOne() = runBlocking {
        val before = annotated(sharedCut = image(mark = 120))
        val chosen = before.circles.first { it.cutImageFilename != null }
        val bytes = cutFile(chosen).readBytes()
        val files = store.cutImagesDir.list()!!.toSet()
        val shared = sharer.shared(sharer.activeEvent!!)
        assertFalse(bytes.contentEquals(shared.cutImages.values.single().readBytes()))

        repeat(2) {
            update(shared, store.event(before.id))
            val after = reopened(before.id)
            assertKept(before, after)
            assertArrayEquals(bytes, cutFile(after.circles.single { it.id == chosen.id }).readBytes())
            assertEquals(files, store.cutImagesDir.list()!!.toSet())
        }
    }

    @Test
    fun updatingFillsInCutsForNewCirclesAndCirclesWithoutOne() = runBlocking {
        val event = imported()
        val mine = store.addCircle(event, "Mine", number = 2, memo = "my own")
        val source = sharer.activeEvent!!
        val circle = source.circles.single()
        sharer.saveCircle(
            source.id, circle.id, 1, 1, circle.blockID, circle.blockName, circle.spaceNumber, circle.spaceNumberSuffix,
            circle.circleName, cutImage = image(mark = 120)
        )
        sharer.addCircle(source, "Added", number = 2, cut = image(mark = 180))
        val shared = sharer.shared(sharer.activeEvent!!)
        update(shared, store.event(event.id))

        val after = reopened(event.id).circles.associateBy { it.circleName }
        assertEquals(setOf("Shared Circle", "Mine", "Added"), after.keys)
        for (incoming in shared.circles) {
            assertArrayEquals(
                shared.cutImages.getValue(incoming.id).readBytes(),
                cutFile(after.getValue(incoming.circleName)).readBytes()
            )
        }
        assertEquals(mine.id, after.getValue("Mine").id)
        assertNull(after.getValue("Mine").cutImageFilename)
    }

    @Test
    fun updatingReplacesACutWhoseFileIsMissing() = runBlocking {
        val before = annotated(sharedCut = image(mark = 120))
        val chosen = before.circles.first { it.cutImageFilename != null }
        assertTrue(cutFile(chosen).delete())
        update(sharer.shared(sharer.activeEvent!!), before)
        assertNotNull(store.cutImage(reopened(before.id).circles.single { it.id == chosen.id }))
    }

    @Test
    fun addingACopyLeavesTheExistingEventAlone() = runBlocking {
        val before = annotated()
        val copy = store.importSharedPackage(sharer.shared(sharer.activeEvent!!), SharedMapDestination.NewEvent)
        assertEquals(before, reopened(before.id))
        assertNotEquals(before.eventNumber, copy.eventNumber)
        assertNotEquals(before.shareID, copy.shareID)
        assertEquals("", reopened(copy.id).circles.single().memo)
    }

    @Test
    fun anUpdateThatNoLongerMatchesWhatWasShownIsRefused() = runBlocking {
        val event = imported()
        val stale = sharer.shared(sharer.activeEvent!!)
        val map = event.maps.single()
        store.updateSpaces(event.id, map.id, map.spaces.take(1).map { MapArea.fromSpace(it, map.spaceSize) })
        val edited = store.event(event.id)
        assertEquals(SharedMapStatus.REPLACES_EDITS, SharedMapStatus.of(stale, edited))
        assertFails(Reason.CHANGED) {
            store.importSharedPackage(stale, SharedMapDestination.Update(event.id, SharedMapStatus.UPDATE))
        }
        assertEquals(edited, reopened(event.id))
    }

    @Test
    fun anOlderRevisionIsReportedBeforeItReplacesAnything() = runBlocking {
        val event = imported()
        val old = sharer.shared(sharer.activeEvent!!)
        val source = sharer.activeEvent!!
        val map = source.maps.single()
        sharer.updateSpaces(source.id, map.id, map.spaces.take(1).map { MapArea.fromSpace(it, map.spaceSize) })
        update(sharer.shared(sharer.activeEvent!!), event)
        assertEquals(SharedMapStatus.OLDER, SharedMapStatus.of(old, store.event(event.id)))
    }

    @Test
    fun aPartlyMatchedGalleryListingCannotUpdateAnEvent() = runBlocking {
        val source = sharer.importEvent(
            "Two Halls",
            page(image(mark = 30), name = "One"),
            page(image(mark = 150), name = "Two", spaces = listOf(space(2, "B", 1, 100, 150)))
        )
        val before = store.importSharedPackage(sharer.shared(source), SharedMapDestination.NewEvent)
        val text = SharedMapWriter(source, sharer.mapImagesDir, sharer.cutImagesDir)
            .writeGalleryListing("https://example.com", "2027-05-03").decodeToString()
        val listing = SharedMapPackage.manifest(text)
        val directory = workingDirectory()
        val matcher = GalleryMapMatcher(listing.maps, directory)

        val one = matcher.match(listOf(sharer.mapSource(source.maps.first())))
        assertEquals(setOf(1), one.keys)
        val partial = SharedMapPackage.gallery(listing, one, directory)
        assertFalse(partial.isComplete)
        assertFails(Reason.INCOMPLETE) { update(partial, before) }
        assertEquals(before, reopened(before.id))

        val all = matcher.match(source.maps.map(sharer::mapSource))
        assertTrue(SharedMapPackage.gallery(listing, all, directory).isComplete)
    }

    @Test
    fun aFailedUpdateLeavesTheOldEventWorking() = runBlocking {
        val before = annotated()
        val shared = sharer.shared(sharer.activeEvent!!)
        val files = store.mapImagesDir.list()!!.toSet()
        shared.mapImages.values.forEach { it.writeText("not an image") }
        assertFails(Reason.UNREADABLE) { update(shared, before) }
        assertEquals(before, reopened(before.id))
        assertEquals(files, store.mapImagesDir.list()!!.toSet())
        assertNotNull(store.mapImage(before.maps.single()))
        SQLiteDatabase.openDatabase(
            store.textDatabaseFile(before.eventNumber).path, null, SQLiteDatabase.OPEN_READONLY
        ).use { database ->
            database.rawQuery("SELECT COUNT(*) FROM ComiketLayoutWC", null).use {
                it.moveToFirst()
                assertEquals(2, it.getInt(0))
            }
        }
    }

    @Test
    fun aDatabaseThatCannotBeBuiltFailsTheImport() = runBlocking {
        val before = annotated()
        store.mapImagesDir.listFiles()!!.forEach { it.delete() }
        assertFails(Reason.COULD_NOT_SAVE) { store.importMaps(before.id, "", listOf(page(day = 2))) }
        assertEquals(before, reopened(before.id))
    }

    @Test
    fun editingAnImportedCircleKeepsItsPenName() = runBlocking {
        val event = imported()
        val circle = event.circles.single()
        store.saveCircle(
            event.id, circle.id, 1, 1, circle.blockID, circle.blockName, circle.spaceNumber, circle.spaceNumberSuffix,
            circle.circleName, memo = "changed"
        )
        val edited = reopened(event.id)
        assertEquals("Pen", edited.circles.single().penName)
        assertEquals("Pen", store.shared(edited).circles.single().penName)
    }
}
