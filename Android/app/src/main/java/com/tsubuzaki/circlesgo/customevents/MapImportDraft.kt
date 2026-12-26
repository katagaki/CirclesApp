package com.tsubuzaki.circlesgo.customevents

import android.graphics.Bitmap
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.time.LocalDate
import java.time.ZoneId

/** The pages of a map being imported. Only thumbnails stay in memory while they are looked over. */
class MapImportDraft(
    private val source: MapSource,
    private val detector: suspend (Bitmap, MapImportKind) -> MapDetectionResult = RasterSpaceDetector::detect
) {
    class Page(val index: Int, val thumbnail: Bitmap) {
        var name by mutableStateOf("")
        var day by mutableIntStateOf(1)
        var detection by mutableStateOf<MapDetectionResult?>(null)
    }

    val pages = mutableStateListOf<Page>()

    /** Set when the last detection could not finish, until another one starts. */
    var error by mutableStateOf<Int?>(null)
        private set

    private var kind = MapImportKind.DOUJIN_BOOTHS
    private var pageCount by mutableIntStateOf(0)

    /** Whether every page has been read for the kind of map that is chosen now. */
    val isReady: Boolean
        get() = pageCount > 0 && pages.size == pageCount && pages.all { it.detection != null }

    suspend fun detect(kind: MapImportKind, pageName: (Int) -> String) {
        this.kind = kind
        error = null
        pages.forEach { it.detection = null }
        try {
            if (pageCount == 0) pageCount = source.pageCount()
            for (index in 0 until pageCount) {
                val bitmap = source.page(index)
                try {
                    if (index == pages.size) {
                        val thumbnail = withContext(Dispatchers.Default) { thumbnail(bitmap) }
                        pages.add(Page(index, thumbnail).apply { name = pageName(index + 1) })
                    }
                    pages[index].detection = detector(bitmap, kind)
                } finally {
                    bitmap.recycle()
                }
            }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            error = (e as? CustomEventException)?.reason?.message ?: R.string.custom_events_detection_failed
        } catch (_: OutOfMemoryError) {
            error = R.string.custom_events_detection_failed
        }
    }

    fun importedPages(firstDay: LocalDate): List<ImportedMapPage> {
        var nextBlockID = 1
        return pages.map { page ->
            val detection = page.detection ?: throw CustomEventException(Reason.UNREADABLE)
            val builder = CustomMapSpaceBuilder(nextBlockID)
            for (area in detection.areas) {
                val (blockName, spaceNumber) = area.identifier() ?: ("?" to 1)
                builder.add(
                    rect = area.rect,
                    blockName = blockName,
                    spaceNumber = spaceNumber,
                    name = area.name,
                    layoutTypeRaw = area.layoutTypeRaw
                )
            }
            nextBlockID = builder.nextBlockID
            ImportedMapPage(
                loadImage = { source.page(page.index) },
                dayID = page.day,
                dayLabel = "",
                dayMillis = firstDay.plusDays(page.day - 1L)
                    .atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli(),
                hallName = page.name,
                supportsSubspaces = kind == MapImportKind.DOUJIN_BOOTHS,
                spaceSize = detection.modalSpaceSize,
                spaces = builder.spaces
            )
        }
    }

    private fun thumbnail(bitmap: Bitmap): Bitmap {
        val (width, height) = CustomMapGeometry.outputSize(bitmap.width, bitmap.height, THUMBNAIL_SIDE)
        val scaled = Bitmap.createScaledBitmap(bitmap, width, height, true)
        return if (scaled === bitmap) bitmap.copy(Bitmap.Config.ARGB_8888, false) else scaled
    }

    companion object {
        const val MAX_DAYS = 14
        private const val THUMBNAIL_SIDE = 256
    }
}
