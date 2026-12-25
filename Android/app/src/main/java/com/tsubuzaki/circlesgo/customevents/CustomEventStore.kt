package com.tsubuzaki.circlesgo.customevents

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Log
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapManifest
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapPackage
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID
import kotlin.math.max
import kotlin.math.roundToInt

class CustomEventStore(context: Context) {

    @Serializable
    private data class Manifest(
        val events: List<CustomEvent> = emptyList(),
        val activeEventID: String? = null,
        val nextEventNumber: Int = BASE_EVENT_NUMBER
    )

    companion object {
        private const val TAG = "CustomEventStore"
        private const val BASE_EVENT_NUMBER = 9000
        private val json = Json {
            ignoreUnknownKeys = true
            encodeDefaults = true
        }
    }

    private val appContext = context.applicationContext
    private val rootDir = File(appContext.filesDir, "CustomEvents").apply { mkdirs() }
    val mapImagesDir = File(rootDir, "Maps").apply { mkdirs() }
    val cutImagesDir = File(rootDir, "Cuts").apply { mkdirs() }
    private val databasesDir = File(rootDir, "Databases").apply { mkdirs() }
    private val manifestFile = File(rootDir, "custom_events.json")

    private val _events = MutableStateFlow<List<CustomEvent>>(emptyList())
    val events: StateFlow<List<CustomEvent>> = _events

    private val _activeEventId = MutableStateFlow<String?>(null)
    val activeEventId: StateFlow<String?> = _activeEventId

    private val _revision = MutableStateFlow(0)
    val revision: StateFlow<Int> = _revision

    private var nextEventNumber: Int = BASE_EVENT_NUMBER

    @Volatile
    var pendingMapId: Int? = null

    init {
        loadManifest()
    }

    val activeEvent: CustomEvent?
        get() {
            val id = _activeEventId.value
            return _events.value.firstOrNull { it.id == id } ?: _events.value.firstOrNull()
        }

    val hasAnyMaps: Boolean
        get() = _events.value.any { it.maps.isNotEmpty() }

    fun textDatabaseFile(eventNumber: Int): File = File(databasesDir, "custom_${eventNumber}.db")

    fun imageDatabaseFile(eventNumber: Int): File = File(databasesDir, "custom_${eventNumber}_images.db")

    fun customMap(mapId: Int): CustomMap? = activeEvent?.maps?.firstOrNull { it.id == mapId }

    fun customCircle(circleId: Int): CustomCircle? = activeEvent?.circles?.firstOrNull { it.id == circleId }

    fun customSpace(mapId: Int, blockId: Int, spaceNumber: Int): CustomMapSpace? =
        customMap(mapId)?.spaces?.firstOrNull { it.blockID == blockId && it.spaceNumber == spaceNumber }

    fun mapImage(map: CustomMap): Bitmap? {
        val file = File(mapImagesDir, "${map.filename}.png")
        return if (file.exists()) BitmapFactory.decodeFile(file.absolutePath) else null
    }

    fun cutImage(circle: CustomCircle): Bitmap? {
        val name = circle.cutImageFilename ?: return null
        val file = File(cutImagesDir, name)
        return if (file.exists()) BitmapFactory.decodeFile(file.absolutePath) else null
    }

    fun dayLabel(dayId: Int, event: CustomEvent? = activeEvent): String {
        val match = event?.days?.firstOrNull { it.id == dayId }
        if (match != null && match.label.isNotBlank()) return match.label
        return appContext.getString(R.string.day_format, dayId)
    }

    fun selectEvent(eventId: String, mapId: Int? = null) {
        if (_events.value.none { it.id == eventId }) return
        pendingMapId = mapId
        _activeEventId.value = eventId
        saveManifest()
        _revision.value += 1
    }

    suspend fun importMaps(
        eventId: String?,
        eventName: String,
        pages: List<ImportedMapPage>
    ): Pair<CustomEvent, CustomMap>? {
        if (pages.isEmpty()) return null

        val currentList = _events.value.toMutableList()
        val existingIdx = if (eventId != null) currentList.indexOfFirst { it.id == eventId } else -1
        val isNewEvent = existingIdx < 0

        var target = if (isNewEvent) {
            val trimmed = eventName.trim().ifEmpty { appContext.getString(R.string.custom_event_untitled) }
            CustomEvent(eventNumber = takeEventNumber(), name = trimmed, shareID = UUID.randomUUID().toString())
        } else {
            currentList[existingIdx]
        }

        val days = target.days.toMutableList()
        val maps = target.maps.toMutableList()
        var nextMapId = target.nextMapID
        var firstAddedMap: CustomMap? = null

        for (page in pages) {
            val (pngBytes, outW, outH) = withContext(Dispatchers.Default) {
                CustomEventDatabaseBuilder.renderOpaquePng(page.bitmap)
            }

            if (days.none { it.id == page.dayID }) {
                val label = page.dayLabel.trim().ifEmpty { appContext.getString(R.string.day_format, page.dayID) }
                days.add(CustomDay(id = page.dayID, label = label))
                days.sortBy { it.id }
            }

            val mapId = nextMapId++
            val filename = "CMAP_${UUID.randomUUID().toString().replace("-", "")}"
            withContext(Dispatchers.IO) {
                File(mapImagesDir, "$filename.png").writeBytes(pngBytes)
            }

            val hallName = page.hallName.trim().ifEmpty {
                appContext.getString(R.string.custom_map_number_format, mapId)
            }
            val customMap = CustomMap(
                id = mapId,
                dayID = page.dayID,
                hallName = hallName,
                filename = filename,
                imageWidth = outW,
                imageHeight = outH,
                spaceSize = page.spaceSize,
                supportsSubspaces = page.supportsSubspaces,
                spaces = page.spaces
            )
            maps.add(customMap)
            if (firstAddedMap == null) firstAddedMap = customMap
        }

        val added = firstAddedMap ?: return null
        target = target.copy(
            days = days,
            maps = maps,
            nextMapID = nextMapId,
            revision = if (isNewEvent) (target.revision ?: 1) else (target.revision ?: 1) + 1
        ).advancingNextIDs()

        if (isNewEvent) {
            currentList.add(target)
        } else {
            currentList[existingIdx] = target
        }

        rebuildDatabases(target, includeImages = true)
        _events.value = currentList
        _activeEventId.value = target.id
        pendingMapId = added.id
        saveManifest()
        _revision.value += 1
        return target to added
    }

    suspend fun saveCircle(
        eventId: String,
        existingCircleId: Int? = null,
        dayId: Int,
        mapId: Int,
        blockId: Int,
        blockName: String,
        spaceNumber: Int,
        spaceNumberSuffix: Int,
        circleName: String,
        penName: String = "",
        descriptionText: String = "",
        memo: String = "",
        color: WebCatalogColor = WebCatalogColor.ORANGE,
        cutImage: Bitmap? = null,
        removeExistingCut: Boolean = false,
        urlString: String = "",
        twitterURLString: String = "",
        pixivURLString: String = ""
    ): CustomCircle? {
        val list = _events.value.toMutableList()
        val idx = list.indexOfFirst { it.id == eventId }
        if (idx < 0) return null
        val event = list[idx]

        val existing = existingCircleId?.let { id -> event.circles.firstOrNull { it.id == id } }
        val circleId = existing?.id ?: event.nextCircleID
        val nextCircleId = if (existing != null) event.nextCircleID else event.nextCircleID + 1
        val previousCut = existing?.cutImageFilename

        var cutFilename = if (removeExistingCut) null else previousCut
        var imagesChanged = removeExistingCut && previousCut != null

        if (cutImage != null) {
            val jpeg = withContext(Dispatchers.Default) { compressCutImage(cutImage) }
            val filename = "CUT_${event.eventNumber}_${circleId}_${UUID.randomUUID().toString().take(8)}.jpg"
            withContext(Dispatchers.IO) {
                File(cutImagesDir, filename).writeBytes(jpeg)
                if (previousCut != null) File(cutImagesDir, previousCut).delete()
            }
            cutFilename = filename
            imagesChanged = true
        } else if (removeExistingCut && previousCut != null) {
            withContext(Dispatchers.IO) { File(cutImagesDir, previousCut).delete() }
        }

        val circle = CustomCircle(
            id = circleId,
            dayID = dayId,
            mapID = mapId,
            blockID = blockId,
            blockName = blockName,
            spaceNumber = spaceNumber,
            spaceNumberSuffix = spaceNumberSuffix,
            circleName = circleName.trim(),
            penName = penName.trim(),
            descriptionText = descriptionText.trim(),
            memo = memo.trim(),
            colorRawValue = color.value,
            cutImageFilename = cutFilename,
            urlString = urlString.trim(),
            twitterURLString = twitterURLString.trim(),
            pixivURLString = pixivURLString.trim()
        )

        val circles = event.circles.toMutableList()
        val circleIdx = circles.indexOfFirst { it.id == circleId }
        if (circleIdx >= 0) circles[circleIdx] = circle else circles.add(circle)

        val updated = event.copy(circles = circles, nextCircleID = nextCircleId).advancingNextIDs()
        rebuildDatabases(updated, includeImages = imagesChanged)
        list[idx] = updated
        _events.value = list
        saveManifest()
        _revision.value += 1
        return circle
    }

    fun updateCircleFavorite(eventId: String, circleId: Int, color: WebCatalogColor, memo: String) {
        val list = _events.value.toMutableList()
        val idx = list.indexOfFirst { it.id == eventId }
        if (idx < 0) return
        val event = list[idx]
        val circles = event.circles.toMutableList()
        val cIdx = circles.indexOfFirst { it.id == circleId }
        if (cIdx < 0) return
        circles[cIdx] = circles[cIdx].copy(colorRawValue = color.value, memo = memo.trim())
        list[idx] = event.copy(circles = circles)
        _events.value = list
        saveManifest()
        _revision.value += 1
    }

    suspend fun deleteCircle(eventId: String, circleId: Int) {
        val list = _events.value.toMutableList()
        val idx = list.indexOfFirst { it.id == eventId }
        if (idx < 0) return
        val event = list[idx]
        val removed = event.circles.firstOrNull { it.id == circleId }
        val removedCut = removed?.cutImageFilename != null
        if (removed?.cutImageFilename != null) {
            withContext(Dispatchers.IO) { File(cutImagesDir, removed.cutImageFilename).delete() }
        }
        val updated = event.copy(circles = event.circles.filterNot { it.id == circleId })
        rebuildDatabases(updated, includeImages = removedCut)
        list[idx] = updated
        _events.value = list
        saveManifest()
        _revision.value += 1
    }

    suspend fun updateSpaces(eventId: String, mapId: Int, areas: List<MapArea>) {
        val list = _events.value.toMutableList()
        val idx = list.indexOfFirst { it.id == eventId }
        if (idx < 0) return
        val event = list[idx]
        val maps = event.maps.toMutableList()
        val mapIdx = maps.indexOfFirst { it.id == mapId }
        if (mapIdx < 0) return

        val builder = CustomMapSpaceBuilder(event.nextBlockID, maps[mapIdx].spaces)
        val movedSpaces = mutableMapOf<String, CustomMapSpace>()

        val ordered = areas.filter { it.keepsOrigin } + areas.filter { !it.keepsOrigin }
        for (area in ordered) {
            val (blockName, spaceNumber) = area.identifier() ?: ("?" to 1)
            val space = builder.add(
                rect = area.rect,
                fixedBlockID = if (area.keepsOrigin) area.origin?.blockID else null,
                blockName = blockName,
                spaceNumber = spaceNumber,
                name = area.name,
                layoutTypeRaw = area.layoutTypeRaw
            )
            val origin = area.origin
            if (origin != null && origin.blockID != null) {
                movedSpaces["${origin.blockID}-${origin.spaceNumber}"] = space
            }
        }

        maps[mapIdx] = maps[mapIdx].copy(spaces = builder.spaces)
        val updatedCircles = event.circles.map { circle ->
            if (circle.mapID != mapId) return@map circle
            val moved = movedSpaces["${circle.blockID}-${circle.spaceNumber}"] ?: return@map circle
            circle.copy(
                blockID = moved.blockID,
                blockName = moved.blockName,
                spaceNumber = moved.spaceNumber,
                spaceNumberSuffix = if (moved.spaceNumber == 0) -1 else circle.spaceNumberSuffix
            )
        }

        val updated = event.copy(
            maps = maps,
            circles = updatedCircles,
            nextBlockID = builder.nextBlockID,
            revision = (event.revision ?: 1) + 1
        )
        rebuildDatabases(updated, includeImages = false)
        list[idx] = updated
        _events.value = list
        saveManifest()
        _revision.value += 1
    }

    suspend fun deleteMap(eventId: String, mapId: Int) {
        val list = _events.value.toMutableList()
        val idx = list.indexOfFirst { it.id == eventId }
        if (idx < 0) return
        val event = list[idx]
        val map = event.maps.firstOrNull { it.id == mapId }
        val removedCircles = event.circles.filter { it.mapID == mapId }
        withContext(Dispatchers.IO) {
            if (map != null) File(mapImagesDir, "${map.filename}.png").delete()
            for (circle in removedCircles) {
                circle.cutImageFilename?.let { File(cutImagesDir, it).delete() }
            }
        }
        val remainingMaps = event.maps.filterNot { it.id == mapId }
        if (remainingMaps.isEmpty()) {
            deleteEvent(eventId)
            return
        }
        val usedDays = remainingMaps.map { it.dayID }.toSet()
        val updated = event.copy(
            maps = remainingMaps,
            circles = event.circles.filterNot { it.mapID == mapId },
            days = event.days.filter { it.id in usedDays },
            revision = (event.revision ?: 1) + 1
        )
        rebuildDatabases(updated, includeImages = true)
        list[idx] = updated
        _events.value = list
        saveManifest()
        _revision.value += 1
    }

    fun setSharedLink(eventId: String, link: CustomEventLink?) {
        val list = _events.value.toMutableList()
        val idx = list.indexOfFirst { it.id == eventId }
        if (idx < 0) return
        list[idx] = list[idx].copy(sharedLink = link)
        _events.value = list
        saveManifest()
    }

    fun setGalleryEntry(eventId: String, entry: CustomEventGalleryEntry?) {
        val list = _events.value.toMutableList()
        val idx = list.indexOfFirst { it.id == eventId }
        if (idx < 0) return
        list[idx] = list[idx].copy(galleryEntry = entry)
        _events.value = list
        saveManifest()
    }

    suspend fun importSharedPackage(pkg: SharedMapPackage): CustomEvent {
        val manifest = pkg.manifest
        val list = _events.value.toMutableList()
        val existingIdx = list.indexOfFirst { it.shareID == manifest.id || it.id == manifest.id }
        val eventNumber = if (existingIdx >= 0) list[existingIdx].eventNumber else takeEventNumber()

        val mapFilenames = mutableMapOf<Int, String>()
        val cutFilenames = mutableMapOf<Int, String>()

        withContext(Dispatchers.IO) {
            for (map in manifest.maps) {
                val raw = pkg.mapImages[map.id] ?: continue
                val bmp = BitmapFactory.decodeByteArray(raw, 0, raw.size) ?: continue
                val (png, _, _) = CustomEventDatabaseBuilder.renderOpaquePng(bmp)
                bmp.recycle()
                val filename = "CMAP_${UUID.randomUUID().toString().replace("-", "")}"
                File(mapImagesDir, "$filename.png").writeBytes(png)
                mapFilenames[map.id] = filename
            }
            for (circle in manifest.circles) {
                val raw = pkg.cutImages[circle.id] ?: continue
                val filename = "CUT_${eventNumber}_${circle.id}_${UUID.randomUUID().toString().take(8)}.jpg"
                File(cutImagesDir, filename).writeBytes(raw)
                cutFilenames[circle.id] = filename
            }
        }

        val event = CustomEvent(
            id = if (existingIdx >= 0) list[existingIdx].id else UUID.randomUUID().toString(),
            eventNumber = eventNumber,
            name = manifest.name.ifBlank { appContext.getString(R.string.custom_event_untitled) },
            days = manifest.toCustomDays(),
            maps = manifest.toCustomMaps(mapFilenames),
            circles = manifest.toCustomCircles(cutFilenames),
            shareID = manifest.id,
            revision = manifest.revision,
            importedRevision = manifest.revision
        ).advancingNextIDs()

        rebuildDatabases(event, includeImages = true)
        if (existingIdx >= 0) list[existingIdx] = event else list.add(event)
        _events.value = list
        _activeEventId.value = event.id
        pendingMapId = event.maps.firstOrNull()?.id
        saveManifest()
        _revision.value += 1
        return event
    }

    suspend fun importGalleryManifest(
        manifest: SharedMapManifest,
        matchedBitmaps: Map<Int, Bitmap>
    ): CustomEvent {
        val mapImageBytes = mutableMapOf<Int, ByteArray>()
        withContext(Dispatchers.Default) {
            for ((mapId, bmp) in matchedBitmaps) {
                val mapMeta = manifest.maps.firstOrNull { it.id == mapId } ?: continue
                val scaled = Bitmap.createScaledBitmap(bmp, mapMeta.width, mapMeta.height, true)
                val (png, _, _) = CustomEventDatabaseBuilder.renderOpaquePng(scaled, maxOutputSide = 8192)
                if (scaled !== bmp) scaled.recycle()
                mapImageBytes[mapId] = png
            }
        }
        val filteredManifest = manifest.copy(
            maps = manifest.maps.filter { mapImageBytes.containsKey(it.id) },
            circles = emptyList()
        )
        return importSharedPackage(
            SharedMapPackage(
                manifest = filteredManifest,
                mapImages = mapImageBytes,
                cutImages = emptyMap()
            )
        )
    }

    suspend fun deleteEvent(eventId: String) {
        val list = _events.value.toMutableList()
        val idx = list.indexOfFirst { it.id == eventId }
        if (idx < 0) return
        val removed = list.removeAt(idx)
        withContext(Dispatchers.IO) {
            for (map in removed.maps) File(mapImagesDir, "${map.filename}.png").delete()
            for (circle in removed.circles) {
                circle.cutImageFilename?.let { File(cutImagesDir, it).delete() }
            }
            textDatabaseFile(removed.eventNumber).delete()
            imageDatabaseFile(removed.eventNumber).delete()
        }
        _events.value = list
        if (_activeEventId.value == eventId) {
            _activeEventId.value = list.firstOrNull()?.id
        }
        saveManifest()
        _revision.value += 1
    }

    suspend fun ensureDatabasesExist(event: CustomEvent) {
        val textFile = textDatabaseFile(event.eventNumber)
        val imageFile = imageDatabaseFile(event.eventNumber)
        val missingText = !textFile.exists()
        val missingImages = !imageFile.exists()
        if (missingText || missingImages) {
            rebuildDatabases(event, includeImages = missingImages)
        }
    }

    private suspend fun rebuildDatabases(event: CustomEvent, includeImages: Boolean) {
        withContext(Dispatchers.IO) {
            try {
                CustomEventDatabaseBuilder.writeTextDatabase(event, textDatabaseFile(event.eventNumber))
                if (includeImages) {
                    CustomEventDatabaseBuilder.writeImageDatabase(
                        event,
                        mapImagesDir,
                        cutImagesDir,
                        imageDatabaseFile(event.eventNumber)
                    )
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to rebuild custom event databases", e)
            }
        }
    }

    private fun takeEventNumber(): Int = nextEventNumber++

    private fun loadManifest() {
        if (!manifestFile.exists()) return
        try {
            val manifest = json.decodeFromString(Manifest.serializer(), manifestFile.readText())
            _events.value = manifest.events.map { event ->
                event.copy(
                    shareID = event.shareID ?: event.id,
                    revision = event.revision ?: 1
                )
            }
            _activeEventId.value = manifest.activeEventID ?: manifest.events.firstOrNull()?.id
            nextEventNumber = max(manifest.nextEventNumber, BASE_EVENT_NUMBER)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to load custom events manifest", e)
        }
    }

    private fun saveManifest() {
        try {
            val manifest = Manifest(
                events = _events.value,
                activeEventID = _activeEventId.value,
                nextEventNumber = nextEventNumber
            )
            val tmp = File(rootDir, ".custom_events.json.tmp")
            tmp.writeText(json.encodeToString(Manifest.serializer(), manifest))
            tmp.renameTo(manifestFile)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to save custom events manifest", e)
        }
    }

    private fun compressCutImage(bitmap: Bitmap): ByteArray {
        val maxDim = 720f
        val maxSide = max(bitmap.width, bitmap.height)
        val target = if (maxSide > maxDim) {
            val scale = maxDim / maxSide
            Bitmap.createScaledBitmap(
                bitmap,
                max(1, (bitmap.width * scale).roundToInt()),
                max(1, (bitmap.height * scale).roundToInt()),
                true
            )
        } else {
            bitmap
        }
        val out = ByteArrayOutputStream()
        target.compress(Bitmap.CompressFormat.JPEG, 85, out)
        if (target !== bitmap) target.recycle()
        return out.toByteArray()
    }
}
