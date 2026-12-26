package com.tsubuzaki.circlesgo.customevents.sharing

import android.net.Uri
import com.tsubuzaki.circlesgo.customevents.BoundedImage
import com.tsubuzaki.circlesgo.customevents.CustomCircle
import com.tsubuzaki.circlesgo.customevents.CustomDay
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.CustomMap
import com.tsubuzaki.circlesgo.customevents.CustomMapGeometry
import com.tsubuzaki.circlesgo.customevents.CustomMapSpace
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.util.UUID
import java.util.zip.ZipFile
import kotlin.math.max

/** A shared map checked and ready to import. Its images wait in [directory] until [discard]. */
class SharedMapPackage private constructor(
    val shareID: String,
    val revision: Int,
    val name: String,
    val days: List<CustomDay>,
    val maps: List<CustomMap>,
    val circles: List<CustomCircle>,
    val mapImages: Map<Int, File>,
    val cutImages: Map<Int, File>,
    val isComplete: Boolean,
    private val directory: File
) {
    fun discard() {
        directory.deleteRecursively()
    }

    @Serializable
    private data class Version(val version: Int)

    companion object {
        const val MAX_MAPS = 48
        private const val MAX_SPACES = 60_000
        private const val MAX_CIRCLES = 20_000
        private const val MAX_SIDE = 8192
        private const val MAX_CUT_SIDE = 2048
        private const val MAX_ID = 10_000_000
        private const val MAX_FILE_BYTES = 256_000_000L
        private const val MAX_MANIFEST_BYTES = 32_000_000L
        private const val MAX_MAP_BYTES = 40_000_000L
        private const val MAX_CUT_BYTES = 4_000_000L
        private const val MAX_EXPANDED_BYTES = 512_000_000L

        private val json = Json { ignoreUnknownKeys = true }

        /** Reads a `.circlesmap` file, unpacking only what its manifest names into [directory]. */
        suspend fun read(input: InputStream, directory: File): SharedMapPackage = withContext(Dispatchers.IO) {
            readingFiles(directory) {
                val archive = File(directory, "package.zip")
                val budget = ByteBudget(MAX_EXPANDED_BYTES)
                input.use { ByteBudget(MAX_FILE_BYTES).copy(it, archive, MAX_FILE_BYTES) }
                ZipFile(archive).use { zip ->
                    val manifestFile = File(directory, "manifest.json")
                    zip.extract("manifest.json", manifestFile, budget, MAX_MANIFEST_BYTES)
                    val manifest = manifest(manifestFile.readText())
                    validate(manifest)
                    val mapImages = manifest.maps.associate { map ->
                        val file = File(directory, "map-${map.id}")
                        zip.extract(map.image, file, budget, MAX_MAP_BYTES)
                        if (BoundedImage.size { file.inputStream() } != map.width to map.height) throw unreadable()
                        map.id to file
                    }
                    val cutImages = manifest.circles.distinctBy { it.id }.mapNotNull { circle ->
                        val path = circle.cut ?: return@mapNotNull null
                        val file = File(directory, "cut-${circle.id}")
                        val isUsable = runCatching {
                            zip.extract(path, file, budget, MAX_CUT_BYTES)
                            BoundedImage.size { file.inputStream() }?.let { max(it.first, it.second) <= MAX_CUT_SIDE }
                        }.getOrNull() == true
                        if (isUsable) circle.id to file else null
                    }.toMap()
                    create(manifest, mapImages, cutImages, isComplete = true, directory)
                }
            }
        }

        /** Makes a package of the published maps the user has the official image for. */
        fun gallery(manifest: SharedMapManifest, images: Map<Int, File>, directory: File): SharedMapPackage {
            validate(manifest)
            val matched = manifest.copy(maps = manifest.maps.filter { it.id in images }, circles = emptyList())
            if (matched.maps.isEmpty()) throw CustomEventException(Reason.INCOMPLETE)
            return create(matched, images, emptyMap(), matched.maps.size == manifest.maps.size, directory)
        }

        fun manifest(text: String): SharedMapManifest = try {
            if (json.decodeFromString<Version>(text).version > SharedMapManifest.CURRENT_VERSION) {
                throw CustomEventException(Reason.NEWER_VERSION)
            }
            json.decodeFromString<SharedMapManifest>(text)
        } catch (e: SerializationException) {
            throw CustomEventException(Reason.UNREADABLE, e)
        }

        fun validate(manifest: SharedMapManifest) {
            val isValid = runCatching { UUID.fromString(manifest.id) }.isSuccess &&
                manifest.maps.size in 1..MAX_MAPS &&
                manifest.maps.sumOf { it.spaces.size } <= MAX_SPACES &&
                manifest.circles.size <= MAX_CIRCLES &&
                manifest.maps.distinctBy { it.id }.size == manifest.maps.size &&
                manifest.maps.all(::isValid)
            if (!isValid) throw unreadable()
        }

        private fun create(
            manifest: SharedMapManifest,
            mapImages: Map<Int, File>,
            cutImages: Map<Int, File>,
            isComplete: Boolean,
            directory: File
        ): SharedMapPackage {
            val mapIDs = manifest.maps.map { it.id }.toSet()
            val circles = manifest.circles.filter {
                isValidID(it.id) && isValidID(it.blockID) && isValidID(it.dayID) &&
                    it.mapID in mapIDs && it.number in 0..MAX_ID
            }.distinctBy { it.id }
            return SharedMapPackage(
                shareID = manifest.id,
                revision = manifest.revision.coerceIn(1, MAX_ID),
                name = cleaned(manifest.name),
                days = days(manifest),
                maps = manifest.maps.map(::map),
                circles = circles.map(::circle),
                mapImages = mapImages,
                cutImages = cutImages,
                isComplete = isComplete,
                directory = directory
            )
        }

        private fun isValidID(id: Int): Boolean = id in 1..MAX_ID

        private fun isValid(map: SharedMapManifest.Map): Boolean =
            isValidID(map.id) && isValidID(map.dayID) &&
                map.width in 1..MAX_SIDE && map.height in 1..MAX_SIDE && map.spaceSize in 1..MAX_SIDE &&
                map.spaces.all { isValidID(it.blockID) && it.number in 0..MAX_ID }

        private fun cleaned(text: String, limit: Int = 200): String = text.trim().take(limit)

        private fun webLink(text: String): String {
            val link = cleaned(text, 2000)
            val scheme = Uri.parse(link).scheme?.lowercase() ?: return link
            return if (scheme == "http" || scheme == "https") link else ""
        }

        private fun days(manifest: SharedMapManifest): List<CustomDay> =
            manifest.maps.map { it.dayID }.distinct().sorted().map { id ->
                val day = manifest.days.firstOrNull { it.id == id }
                CustomDay(
                    id = id,
                    label = cleaned(day?.label.orEmpty()),
                    epochMillis = SharedMapManifest.parseIsoDate(day?.date.orEmpty()) ?: System.currentTimeMillis()
                )
            }

        private fun map(map: SharedMapManifest.Map): CustomMap {
            val spaces = map.spaces.map { space ->
                CustomMapSpace(
                    blockID = space.blockID,
                    blockName = cleaned(space.block),
                    spaceNumber = space.number,
                    name = cleaned(space.name.orEmpty()).ifEmpty { null },
                    x = space.x.coerceIn(0, map.width - 1),
                    y = space.y.coerceIn(0, map.height - 1),
                    width = space.width?.coerceIn(1, map.width),
                    height = space.height?.coerceIn(1, map.height),
                    layoutTypeRaw = space.layout
                )
            }.distinctBy { it.id }
            val (width, height) = CustomMapGeometry.outputSize(map.width, map.height)
            return CustomMapGeometry.fitted(
                CustomMap(
                    id = map.id,
                    dayID = map.dayID,
                    hallName = cleaned(map.name),
                    filename = "",
                    imageWidth = map.width,
                    imageHeight = map.height,
                    spaceSize = map.spaceSize,
                    supportsSubspaces = map.supportsSubspaces,
                    spaces = spaces
                ),
                width,
                height
            )
        }

        private fun circle(circle: SharedMapManifest.Circle): CustomCircle = CustomCircle(
            id = circle.id,
            dayID = circle.dayID,
            mapID = circle.mapID,
            blockID = circle.blockID,
            blockName = cleaned(circle.block),
            spaceNumber = circle.number,
            spaceNumberSuffix = if (circle.suffix in -1..2) circle.suffix else -1,
            circleName = cleaned(circle.name),
            penName = cleaned(circle.penName),
            descriptionText = cleaned(circle.description, 5000),
            urlString = webLink(circle.url),
            twitterURLString = webLink(circle.twitterURL),
            pixivURLString = webLink(circle.pixivURL),
            sourceID = circle.id
        )

        private suspend fun <T> readingFiles(directory: File, block: suspend () -> T): T {
            directory.mkdirs()
            try {
                return block()
            } catch (e: Throwable) {
                directory.deleteRecursively()
                throw if (e is IOException || e is IllegalArgumentException) {
                    CustomEventException(Reason.UNREADABLE, e)
                } else {
                    e
                }
            }
        }

        private fun ZipFile.extract(path: String, file: File, budget: ByteBudget, limit: Long) {
            val entry = getEntry(path)?.takeUnless { it.isDirectory } ?: throw unreadable()
            getInputStream(entry).use { budget.copy(it, file, limit) }
        }

        private fun unreadable() = CustomEventException(Reason.UNREADABLE)
    }
}
