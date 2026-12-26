package com.tsubuzaki.circlesgo.customevents

import android.graphics.Bitmap
import android.graphics.Color
import com.tsubuzaki.circlesgo.R
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.yield
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.File
import java.time.LocalDate
import java.util.Random

@RunWith(RobolectricTestRunner::class)
class MapDetectionTest {

    private fun grid(seed: Int, spread: Int): Bitmap {
        val (width, height) = 1024 to 800
        val pixels = IntArray(width * height) { Color.BLACK }
        val random = Random(seed.toLong())
        for (row in 0 until 14) for (column in 0 until 30) {
            val left = 10 + column * 30
            val top = 8 + row * 48 + random.nextInt(spread)
            for (y in top until top + 20) pixels.fill(Color.WHITE, y * width + left, y * width + left + 20)
        }
        return Bitmap.createBitmap(pixels, width, height, Bitmap.Config.ARGB_8888)
    }

    private fun source(vararg sizes: Int = intArrayOf(256)): MapSource {
        val file = File.createTempFile("map", ".png", context.cacheDir)
        file.outputStream().use { image(sizes.first(), sizes.first()).compress(Bitmap.CompressFormat.PNG, 100, it) }
        return MapSource.image(file)
    }

    private val found = MapDetectionResult(listOf(MapArea(rect = MapRect(1f, 1f, 40f, 40f), code = "A01")), 40)

    @Test
    fun findsEveryBoothInAStaggeredGrid() = runBlocking {
        for (seed in 1..30) for (spread in listOf(1, 16, 24)) {
            val areas = RasterSpaceDetector.detect(grid(seed, spread), MapImportKind.DOUJIN_BOOTHS).areas
            assertEquals("seed $seed, spread $spread", 420, areas.size)
            if (spread == 1) {
                assertEquals((0 until 30).map { 10f + it * 30 }, areas.take(30).map { it.rect.x })
            }
        }
    }

    @Test
    fun aFailedDetectionCanBeTriedAgain() = runBlocking {
        var fails = true
        val draft = MapImportDraft(source()) { _, _ -> if (fails) throw IllegalArgumentException() else found }
        draft.detect(MapImportKind.DOUJIN_BOOTHS) { "Map $it" }
        assertEquals(R.string.custom_events_detection_failed, draft.error)
        assertFalse(draft.isReady)
        fails = false
        draft.detect(MapImportKind.DOUJIN_BOOTHS) { "Map $it" }
        assertNull(draft.error)
        assertTrue(draft.isReady)
        assertEquals("Map 1", draft.pages.single().name)
    }

    @Test
    fun changingTheKindWaitsForItsOwnResult() = runBlocking {
        val finished = CompletableDeferred<Unit>()
        val draft = MapImportDraft(source()) { _, kind ->
            if (kind == MapImportKind.GENERAL_AREAS) finished.await()
            found
        }
        draft.detect(MapImportKind.DOUJIN_BOOTHS) { "$it" }
        assertTrue(draft.isReady)
        val second = launch { draft.detect(MapImportKind.GENERAL_AREAS) { "$it" } }
        while (draft.isReady) yield()
        finished.complete(Unit)
        second.join()
        assertTrue(draft.isReady)
        assertFalse(draft.importedPages(LocalDate.parse("2027-05-03")).single().supportsSubspaces)
    }

    @Test
    fun assignedDaysCountFromTheEventDate() = runBlocking {
        val draft = MapImportDraft(source()) { _, _ -> found }
        draft.detect(MapImportKind.DOUJIN_BOOTHS) { "$it" }
        draft.pages.single().day = 3
        val page = draft.importedPages(LocalDate.parse("2027-05-03")).single()
        assertEquals(3, page.dayID)
        assertEquals(millis("2027-05-05"), page.dayMillis)
    }

    @Test
    fun anUnreadableFileIsReported() = runBlocking {
        val file = File.createTempFile("map", ".png", context.cacheDir).apply { writeText("nothing") }
        val draft = MapImportDraft(MapSource.image(file)) { _, _ -> found }
        draft.detect(MapImportKind.DOUJIN_BOOTHS) { "$it" }
        assertEquals(R.string.custom_events_error_unreadable, draft.error)
        assertFalse(draft.isReady)
    }
}
