package com.tsubuzaki.circlesgo.customevents

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapPackage
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapWriter
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.fail
import org.robolectric.RuntimeEnvironment
import java.io.File
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

val context: Context get() = RuntimeEnvironment.getApplication()

fun workingDirectory() = File(context.cacheDir, "test-${UUID.randomUUID()}")

fun millis(date: String): Long =
    LocalDate.parse(date).atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()

fun image(width: Int = 256, height: Int = 256, mark: Int = 40): Bitmap =
    Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).also { bitmap ->
        Canvas(bitmap).apply {
            drawColor(Color.WHITE)
            val paint = Paint().apply { color = Color.BLACK }
            drawRect(mark.toFloat(), 30f, mark + 60f, 90f, paint)
        }
    }

fun space(blockID: Int, block: String, number: Int, x: Int, y: Int, width: Int = 40, height: Int = 40) =
    CustomMapSpace(blockID, block, number, null, x, y, width, height, 1)

fun page(
    image: Bitmap = image(),
    day: Int = 1,
    date: String = "2027-05-03",
    name: String = "Hall",
    spaces: List<CustomMapSpace> = listOf(space(1, "A", 1, 10, 20), space(1, "A", 2, 60, 20))
) = ImportedMapPage(
    loadImage = { image.copy(Bitmap.Config.ARGB_8888, false) },
    dayID = day,
    dayLabel = "",
    dayMillis = millis(date),
    hallName = name,
    spaces = spaces
)

suspend fun CustomEventStore.importEvent(name: String, vararg pages: ImportedMapPage = arrayOf(page())): CustomEvent =
    importMaps(null, name, pages.toList())!!.first

suspend fun CustomEventStore.addCircle(
    event: CustomEvent,
    name: String,
    number: Int = 1,
    penName: String = "",
    memo: String = "",
    cut: Bitmap? = null
): CustomCircle = saveCircle(
    eventId = event.id,
    dayId = 1,
    mapId = 1,
    blockId = 1,
    blockName = "A",
    spaceNumber = number,
    spaceNumberSuffix = 0,
    circleName = name,
    penName = penName,
    memo = memo,
    cutImage = cut
)!!

fun CustomEventStore.event(id: String): CustomEvent = events.value.single { it.id == id }

suspend fun CustomEventStore.shared(event: CustomEvent, includesCircles: Boolean = true): SharedMapPackage =
    SharedMapPackage.read(
        SharedMapWriter(event, mapImagesDir, cutImagesDir).write(includesCircles).inputStream(),
        workingDirectory()
    )

/** What another person's copy of the app would hold, kept away from the store under test. */
fun otherDevice(): CustomEventStore =
    CustomEventStore(object : android.content.ContextWrapper(context) {
        private val directory = workingDirectory().apply { mkdirs() }
        override fun getApplicationContext() = this
        override fun getFilesDir() = directory
    })

fun assertFails(reason: CustomEventException.Reason, block: suspend () -> Unit) = runBlocking {
    try {
        block()
    } catch (e: CustomEventException) {
        assertEquals(reason, e.reason)
        return@runBlocking
    }
    fail("expected $reason")
}
