package com.tsubuzaki.circlesgo.customevents.sharing

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.CustomMap
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.json.Json
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.OutputStream
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

/** Writes an event for other people, as a `.circlesmap` file or as a gallery listing. */
class SharedMapWriter(
    private val event: CustomEvent,
    private val mapImagesDir: File,
    private val cutImagesDir: File
) {
    suspend fun write(includesCircles: Boolean, output: OutputStream) = writing {
        val manifest = SharedMapManifest.fromEvent(event, includesCircles)
        ZipOutputStream(output).use { zip ->
            zip.putNextEntry(ZipEntry("manifest.json"))
            zip.write(json.encodeToString(manifest).toByteArray())
            zip.closeEntry()
            for (map in event.maps) {
                ensureActive()
                val bitmap = image(map)
                zip.putNextEntry(ZipEntry("maps/${map.id}.webp"))
                val isWritten = bitmap.compress(webP, 85, zip)
                bitmap.recycle()
                if (!isWritten) throw IOException("could not write map ${map.id}")
                zip.closeEntry()
            }
            if (!includesCircles) return@use
            for (circle in event.circles) {
                val file = circle.cutImageFilename?.let { File(cutImagesDir, it) }?.takeIf { it.exists() } ?: continue
                zip.putNextEntry(ZipEntry("cuts/${circle.id}.jpg"))
                file.inputStream().use { it.copyTo(zip) }
                zip.closeEntry()
            }
        }
    }

    suspend fun write(includesCircles: Boolean): ByteArray =
        ByteArrayOutputStream().also { write(includesCircles, it) }.toByteArray()

    /** Writes the marked areas alone. The first day moves to [eventDate] and the others keep their distance from it. */
    suspend fun writeGalleryListing(source: String, eventDate: String): ByteArray = writing {
        val base = SharedMapManifest.fromEvent(event, includesCircles = false)
        val maps = event.maps.zip(base.maps).filter { (map, _) -> map.spaces.isNotEmpty() }.map { (map, entry) ->
            ensureActive()
            val bitmap = image(map)
            val fingerprint = MapFingerprint.fromBitmap(bitmap).encoded
            bitmap.recycle()
            entry.copy(image = "", fingerprint = fingerprint)
        }
        val dates = base.days.associate { it.id to LocalDate.parse(it.date) }
        val shift = dates.values.minOrNull()?.let { ChronoUnit.DAYS.between(it, LocalDate.parse(eventDate)) } ?: 0
        val days = base.days.map { it.copy(date = dates.getValue(it.id).plusDays(shift).toString()) }
        val manifest = base.copy(days = days, maps = maps, source = source.trim(), eventDate = eventDate)
        json.encodeToString(manifest).toByteArray()
    }

    private fun image(map: CustomMap): Bitmap =
        BitmapFactory.decodeFile(File(mapImagesDir, "${map.filename}.png").path)
            ?.takeIf { it.width == map.imageWidth && it.height == map.imageHeight }
            ?: throw IOException("missing image for map ${map.id}")

    private suspend fun <T> writing(block: suspend kotlinx.coroutines.CoroutineScope.() -> T): T = try {
        withContext(Dispatchers.IO) { block() }
    } catch (e: IOException) {
        throw CustomEventException(Reason.COULD_NOT_WRITE, e)
    }

    companion object {
        /** The relay and iOS read a missing field as absent, and refuse an explicit null. */
        @OptIn(ExperimentalSerializationApi::class)
        private val json = Json {
            encodeDefaults = true
            explicitNulls = false
        }

        @Suppress("DEPRECATION")
        private val webP: Bitmap.CompressFormat
            get() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                Bitmap.CompressFormat.WEBP_LOSSY
            } else {
                Bitmap.CompressFormat.WEBP
            }
    }
}
