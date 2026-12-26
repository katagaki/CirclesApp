package com.tsubuzaki.circlesgo.customevents.sharing

import android.graphics.Bitmap
import com.tsubuzaki.circlesgo.customevents.CustomEventDatabaseBuilder
import com.tsubuzaki.circlesgo.customevents.CustomMapGeometry
import com.tsubuzaki.circlesgo.customevents.MapSource
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.util.UUID
import kotlin.math.abs

/** Finds which published maps the user's own files show, and sizes them so the areas line up. */
class GalleryMapMatcher(private val maps: List<SharedMapManifest.Map>, private val directory: File) {

    suspend fun match(sources: List<MapSource>): Map<Int, File> = withContext(Dispatchers.IO) {
        directory.mkdirs()
        val matches = mutableMapOf<Int, Pair<Double, File>>()
        for (source in sources) {
            repeat(source.pageCount()) { index ->
                val page = source.page(index)
                try {
                    val (map, similarity) = bestMap(page) ?: return@repeat
                    val previous = matches[map.id]
                    if (previous != null && previous.first >= similarity) return@repeat
                    val file = File(directory, "map-${map.id}-${UUID.randomUUID()}.png")
                    val (width, height) = CustomMapGeometry.outputSize(map.width, map.height)
                    CustomEventDatabaseBuilder.writeOpaquePng(page, width, height, file)
                    previous?.second?.delete()
                    matches[map.id] = similarity to file
                } finally {
                    page.recycle()
                }
            }
        }
        matches.mapValues { it.value.second }
    }

    private fun bestMap(page: Bitmap): Pair<SharedMapManifest.Map, Double>? {
        val fingerprint = MapFingerprint.fromBitmap(page)
        val ratio = page.width.toDouble() / page.height
        return maps
            .filter { abs(ratio * it.height / it.width - 1.0) < 0.01 }
            .mapNotNull { map ->
                map.fingerprint?.let(MapFingerprint::decode)?.let { map to it.similarity(fingerprint) }
            }
            .filter { it.second >= MapFingerprint.MINIMUM_SIMILARITY }
            .maxByOrNull { it.second }
    }
}
