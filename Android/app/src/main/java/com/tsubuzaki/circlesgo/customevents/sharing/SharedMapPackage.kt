package com.tsubuzaki.circlesgo.customevents.sharing

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

data class SharedMapPackage(
    val manifest: SharedMapManifest,
    val mapImages: Map<Int, ByteArray>,
    val cutImages: Map<Int, ByteArray>
) {
    companion object {
        private const val MAX_MAPS = 48
        private const val MAX_SPACES = 60_000
        private const val MAX_CIRCLES = 20_000

        private val json = Json {
            ignoreUnknownKeys = true
            encodeDefaults = true
        }

        suspend fun writeBytes(
            event: CustomEvent,
            includesCircles: Boolean,
            mapImagesDir: File,
            cutImagesDir: File
        ): ByteArray = withContext(Dispatchers.IO) {
            val manifest = SharedMapManifest.fromEvent(event, includesCircles)
            val out = ByteArrayOutputStream()
            ZipOutputStream(out).use { zip ->
                zip.putNextEntry(ZipEntry("manifest.json"))
                zip.write(json.encodeToString(SharedMapManifest.serializer(), manifest).toByteArray())
                zip.closeEntry()

                for (map in event.maps) {
                    val pngFile = File(mapImagesDir, "${map.filename}.png")
                    if (!pngFile.exists()) continue
                    val bitmap = BitmapFactory.decodeFile(pngFile.absolutePath) ?: continue
                    val webp = encodeWebP(bitmap)
                    bitmap.recycle()
                    zip.putNextEntry(ZipEntry("maps/${map.id}.webp"))
                    zip.write(webp)
                    zip.closeEntry()
                }

                if (includesCircles) {
                    for (circle in event.circles) {
                        val cutName = circle.cutImageFilename ?: continue
                        val cutFile = File(cutImagesDir, cutName)
                        if (!cutFile.exists()) continue
                        zip.putNextEntry(ZipEntry("cuts/${circle.id}.jpg"))
                        zip.write(cutFile.readBytes())
                        zip.closeEntry()
                    }
                }
            }
            out.toByteArray()
        }

        suspend fun writeToFile(
            event: CustomEvent,
            includesCircles: Boolean,
            mapImagesDir: File,
            cutImagesDir: File,
            outputFile: File
        ): File = withContext(Dispatchers.IO) {
            val bytes = writeBytes(event, includesCircles, mapImagesDir, cutImagesDir)
            outputFile.parentFile?.mkdirs()
            FileOutputStream(outputFile).use { it.write(bytes) }
            outputFile
        }

        suspend fun read(inputStream: InputStream): SharedMapPackage = withContext(Dispatchers.IO) {
            val entries = mutableMapOf<String, ByteArray>()
            ZipInputStream(inputStream).use { zip ->
                var entry = zip.nextEntry
                while (entry != null) {
                    if (!entry.isDirectory) {
                        entries[entry.name] = zip.readBytes()
                    }
                    zip.closeEntry()
                    entry = zip.nextEntry
                }
            }

            val manifestBytes = entries["manifest.json"]
                ?: throw IllegalArgumentException("Missing manifest.json")
            val manifest = json.decodeFromString(
                SharedMapManifest.serializer(),
                manifestBytes.decodeToString()
            )
            require(manifest.version <= SharedMapManifest.CURRENT_VERSION) {
                "Newer .circlesmap version: ${manifest.version}"
            }
            require(manifest.maps.isNotEmpty() && manifest.maps.size <= MAX_MAPS) {
                "Invalid map count"
            }
            require(manifest.maps.sumOf { it.spaces.size } <= MAX_SPACES) {
                "Too many spaces"
            }
            require(manifest.circles.size <= MAX_CIRCLES) {
                "Too many circles"
            }

            val mapImages = mutableMapOf<Int, ByteArray>()
            for (map in manifest.maps) {
                val imgBytes = entries[map.image]
                    ?: throw IllegalArgumentException("Missing map image ${map.image}")
                mapImages[map.id] = imgBytes
            }

            val cutImages = mutableMapOf<Int, ByteArray>()
            for (circle in manifest.circles) {
                val cutPath = circle.cut ?: continue
                entries[cutPath]?.let { cutImages[circle.id] = it }
            }

            SharedMapPackage(
                manifest = manifest,
                mapImages = mapImages,
                cutImages = cutImages
            )
        }

        @Suppress("DEPRECATION")
        private fun encodeWebP(bitmap: Bitmap): ByteArray {
            val out = ByteArrayOutputStream()
            val format = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                Bitmap.CompressFormat.WEBP_LOSSY
            } else {
                Bitmap.CompressFormat.WEBP
            }
            bitmap.compress(format, 85, out)
            return out.toByteArray()
        }
    }
}
