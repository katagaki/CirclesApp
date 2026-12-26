package com.tsubuzaki.circlesgo.customevents

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Log
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.sharing.MapRelayClient
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapDestination
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapMerger
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapPackage
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapStatus
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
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
        private const val BUILDING_SUFFIX = ".tmp"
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
    private val mutex = Mutex()

    @Volatile
    var pendingMapId: Int? = null

    init {
        discardInterruptedDatabases()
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

    /** The space size of a map on screen, or null when it belongs to the catalog. */
    fun spaceSize(eventNumber: Int, mapId: Int): Int? =
        _events.value.firstOrNull { it.eventNumber == eventNumber }?.maps?.firstOrNull { it.id == mapId }?.spaceSize

    fun customCircle(circleId: Int): CustomCircle? = activeEvent?.circles?.firstOrNull { it.id == circleId }

    fun customSpace(mapId: Int, blockId: Int, spaceNumber: Int): CustomMapSpace? =
        customMap(mapId)?.spaces?.firstOrNull { it.blockID == blockId && it.spaceNumber == spaceNumber }

    fun mapImage(map: CustomMap): Bitmap? {
        val file = mapImageFile(map.filename)
        return if (file.exists()) BitmapFactory.decodeFile(file.absolutePath) else null
    }

    fun mapSource(map: CustomMap): MapSource = MapSource.image(mapImageFile(map.filename))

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

    suspend fun selectEvent(eventId: String, mapId: Int? = null) = mutex.withLock {
        if (_events.value.none { it.id == eventId }) return@withLock
        pendingMapId = mapId
        _activeEventId.value = eventId
        _revision.value += 1
        try {
            writeManifest(_events.value)
        } catch (e: CustomEventException) {
            Log.w(TAG, "Selected event was not remembered", e)
        }
    }

    suspend fun importMaps(
        eventId: String?,
        eventName: String,
        pages: List<ImportedMapPage>
    ): Pair<CustomEvent, CustomMap>? = editing { changes ->
        if (pages.isEmpty()) return@editing null
        val existing = _events.value.firstOrNull { it.id == eventId }
        val target = existing ?: CustomEvent(
            eventNumber = takeEventNumber(),
            name = eventName.trim().ifEmpty { appContext.getString(R.string.custom_event_untitled) },
            shareID = UUID.randomUUID().toString()
        )
        val days = target.days.toMutableList()
        val added = mutableListOf<CustomMap>()

        for (page in pages) {
            if (days.none { it.id == page.dayID }) {
                val label = page.dayLabel.trim().ifEmpty { appContext.getString(R.string.day_format, page.dayID) }
                days.add(CustomDay(id = page.dayID, label = label, epochMillis = page.dayMillis))
            }
            val mapId = target.nextMapID + added.size
            val filename = newMapFilename()
            val bitmap = page.loadImage()
            val map = CustomMap(
                id = mapId,
                dayID = page.dayID,
                hallName = page.hallName.trim().ifEmpty {
                    appContext.getString(R.string.custom_map_number_format, mapId)
                },
                filename = filename,
                imageWidth = bitmap.width,
                imageHeight = bitmap.height,
                spaceSize = page.spaceSize,
                supportsSubspaces = page.supportsSubspaces,
                spaces = page.spaces
            )
            val (width, height) = CustomMapGeometry.outputSize(bitmap.width, bitmap.height)
            writeMapImage(bitmap, width, height, changes.add(mapImageFile(filename)))
            added.add(CustomMapGeometry.fitted(map, width, height))
        }

        val event = target.copy(
            days = days.sortedBy { it.id },
            maps = target.maps + added,
            revision = if (existing == null) target.revision ?: 1 else (target.revision ?: 1) + 1
        ).advancingNextIDs()
        commit(event, changes, includeImages = true, showing = added.first().id)
        event to added.first()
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
        penName: String? = null,
        descriptionText: String = "",
        memo: String = "",
        color: WebCatalogColor = WebCatalogColor.ORANGE,
        cutImage: Bitmap? = null,
        removeExistingCut: Boolean = false,
        urlString: String = "",
        twitterURLString: String = "",
        pixivURLString: String = ""
    ): CustomCircle? = editing { changes ->
        val event = _events.value.firstOrNull { it.id == eventId } ?: return@editing null
        val existing = event.circles.firstOrNull { it.id == existingCircleId }
        val circleId = existing?.id ?: event.nextCircleID
        val previousCut = existing?.cutImageFilename
        val cutFilename = when {
            cutImage != null -> newCutFilename(event.eventNumber, circleId).also { filename ->
                val file = changes.add(File(cutImagesDir, filename))
                withContext(Dispatchers.IO) { file.writeBytes(compressCutImage(cutImage)) }
            }
            removeExistingCut -> null
            else -> previousCut
        }
        if (cutFilename != previousCut) previousCut?.let { changes.obsolete(File(cutImagesDir, it)) }

        val circle = CustomCircle(
            id = circleId,
            dayID = dayId,
            mapID = mapId,
            blockID = blockId,
            blockName = blockName,
            spaceNumber = spaceNumber,
            spaceNumberSuffix = spaceNumberSuffix,
            circleName = circleName.trim(),
            penName = penName?.trim() ?: existing?.penName.orEmpty(),
            descriptionText = descriptionText.trim(),
            memo = memo.trim(),
            colorRawValue = color.value,
            cutImageFilename = cutFilename,
            urlString = urlString.trim(),
            twitterURLString = twitterURLString.trim(),
            pixivURLString = pixivURLString.trim(),
            sourceID = existing?.sourceID
        )
        val circles = if (existing != null) {
            event.circles.map { if (it.id == circleId) circle else it }
        } else {
            event.circles + circle
        }
        commit(
            event.copy(circles = circles).advancingNextIDs(),
            changes,
            includeImages = cutFilename != previousCut
        )
        circle
    }

    suspend fun deleteCircle(eventId: String, circleId: Int) = editing { changes ->
        val event = _events.value.firstOrNull { it.id == eventId } ?: return@editing
        val cut = event.circles.firstOrNull { it.id == circleId }?.cutImageFilename
        if (cut != null) changes.obsolete(File(cutImagesDir, cut))
        commit(
            event.copy(circles = event.circles.filterNot { it.id == circleId }),
            changes,
            includeImages = cut != null
        )
    }

    suspend fun updateSpaces(eventId: String, mapId: Int, areas: List<MapArea>) = editing { changes ->
        val event = _events.value.firstOrNull { it.id == eventId } ?: return@editing
        val map = event.maps.firstOrNull { it.id == mapId } ?: return@editing

        val builder = CustomMapSpaceBuilder(event.nextBlockID, map.spaces)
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

        val updatedMap = CustomMapGeometry.fitted(map.copy(spaces = builder.spaces), map.imageWidth, map.imageHeight)
        val circles = event.circles.map { circle ->
            if (circle.mapID != mapId) return@map circle
            val moved = movedSpaces["${circle.blockID}-${circle.spaceNumber}"] ?: return@map circle
            circle.copy(
                blockID = moved.blockID,
                blockName = moved.blockName,
                spaceNumber = moved.spaceNumber,
                spaceNumberSuffix = if (moved.spaceNumber == 0) -1 else circle.spaceNumberSuffix
            )
        }
        commit(
            event.copy(
                maps = event.maps.map { if (it.id == mapId) updatedMap else it },
                circles = circles,
                nextBlockID = builder.nextBlockID,
                revision = (event.revision ?: 1) + 1
            ),
            changes,
            includeImages = false
        )
    }

    suspend fun deleteMap(eventId: String, mapId: Int) = editing { changes ->
        val event = _events.value.firstOrNull { it.id == eventId } ?: return@editing
        val map = event.maps.firstOrNull { it.id == mapId } ?: return@editing
        val remainingMaps = event.maps - map
        if (remainingMaps.isEmpty()) {
            remove(event, changes)
            return@editing
        }
        changes.obsolete(mapImageFile(map.filename))
        val removedCircles = event.circles.filter { it.mapID == mapId }
        for (circle in removedCircles) circle.cutImageFilename?.let { changes.obsolete(File(cutImagesDir, it)) }
        val usedDays = remainingMaps.map { it.dayID }.toSet()
        commit(
            event.copy(
                maps = remainingMaps,
                circles = event.circles - removedCircles.toSet(),
                days = event.days.filter { it.id in usedDays },
                revision = (event.revision ?: 1) + 1
            ),
            changes,
            includeImages = true
        )
    }

    suspend fun deleteEvent(eventId: String) = editing { changes ->
        _events.value.firstOrNull { it.id == eventId }?.let { remove(it, changes) }
    }

    /** Takes an event's shared copies offline. Each record is kept until the relay confirms its removal. */
    suspend fun withdraw(eventId: String, relay: MapRelayClient) {
        val event = _events.value.firstOrNull { it.id == eventId } ?: return
        event.sharedLink?.let { link ->
            if (!link.isExpired) relay.delete(link)
            setSharedLink(eventId, null)
        }
        event.galleryEntry?.let { entry ->
            relay.withdraw(entry)
            setGalleryEntry(eventId, null)
        }
    }

    suspend fun setSharedLink(eventId: String, link: CustomEventLink?) =
        updateSharing(eventId) { it.copy(sharedLink = link) }

    suspend fun setGalleryEntry(eventId: String, entry: CustomEventGalleryEntry?) =
        updateSharing(eventId) { it.copy(galleryEntry = entry) }

    fun eventSharedAs(shareID: String): CustomEvent? = _events.value.firstOrNull { it.isSharedAs(shareID) }

    suspend fun importSharedPackage(
        shared: SharedMapPackage,
        destination: SharedMapDestination
    ): CustomEvent = editing { changes ->
        val existing = (destination as? SharedMapDestination.Update)?.let { update ->
            val event = _events.value.firstOrNull { it.id == update.eventID }
            if (event == null || !event.isSharedAs(shared.shareID) ||
                SharedMapStatus.of(shared, event) != update.agreedStatus
            ) {
                throw CustomEventException(Reason.CHANGED)
            }
            if (!shared.isComplete) throw CustomEventException(Reason.INCOMPLETE)
            event
        }

        val maps = shared.maps.map { map ->
            val filename = newMapFilename()
            val image = shared.mapImages.getValue(map.id)
            val bitmap = withContext(Dispatchers.IO) {
                BoundedImage.decode(CustomMapGeometry.MAX_SIDE) { image.inputStream() }
            } ?: throw CustomEventException(Reason.UNREADABLE)
            writeMapImage(bitmap, map.imageWidth, map.imageHeight, changes.add(mapImageFile(filename)))
            map.id to filename
        }.toMap()

        val merged: CustomEvent
        val circleIDs: Map<Int, Int>
        if (existing != null) {
            val merger = SharedMapMerger(shared, existing)
            merged = merger.event
            circleIDs = merger.incomingCircleIDs
            existing.maps.forEach { changes.obsolete(mapImageFile(it.filename)) }
        } else {
            merged = CustomEvent(
                eventNumber = takeEventNumber(),
                name = shared.name.ifEmpty { appContext.getString(R.string.custom_event_untitled) },
                days = shared.days,
                maps = shared.maps,
                circles = shared.circles,
                shareID = shared.shareID.takeIf { eventSharedAs(it) == null } ?: UUID.randomUUID().toString(),
                revision = shared.revision,
                importedRevision = shared.revision
            ).advancingNextIDs()
            circleIDs = shared.circles.associate { it.id to it.id }
        }

        val keptCuts = merged.circles
            .filter { circle -> circle.cutImageFilename?.let { File(cutImagesDir, it).exists() } == true }
            .map { it.id }
            .toSet()
        val newCuts = mutableMapOf<Int, String>()
        for ((incomingID, circleID) in circleIDs) {
            if (circleID in keptCuts) continue
            val image = shared.cutImages[incomingID] ?: continue
            val filename = newCutFilename(merged.eventNumber, circleID)
            val file = changes.add(File(cutImagesDir, filename))
            withContext(Dispatchers.IO) { image.copyTo(file) }
            newCuts[circleID] = filename
        }
        val event = merged.copy(
            days = merged.days.map { day ->
                day.copy(label = day.label.ifEmpty { appContext.getString(R.string.day_format, day.id) })
            },
            maps = merged.maps.map { it.copy(filename = maps.getValue(it.id)) },
            circles = merged.circles.map { circle ->
                newCuts[circle.id]?.let { circle.copy(cutImageFilename = it) } ?: circle
            }
        )
        commit(event, changes, includeImages = true, showing = event.maps.first().id)
        event
    }

    suspend fun ensureDatabasesExist(event: CustomEvent) = mutex.withLock {
        val textFile = textDatabaseFile(event.eventNumber)
        val imageFile = imageDatabaseFile(event.eventNumber)
        if (!textFile.exists() || !imageFile.exists()) {
            withContext(Dispatchers.IO) {
                buildDatabases(event, includeImages = !imageFile.exists()).forEach { (built, file) ->
                    move(built, file)
                }
            }
        }
    }

    /** Files an edit wrote, removed again if it fails, and files to drop once it is saved. */
    private class Changes {
        val added = mutableListOf<File>()
        val obsolete = mutableListOf<File>()

        fun add(file: File): File = file.also(added::add)

        fun obsolete(file: File) {
            obsolete.add(file)
        }
    }

    private suspend fun <T> editing(block: suspend (Changes) -> T): T = mutex.withLock {
        val changes = Changes()
        try {
            block(changes)
        } catch (e: Throwable) {
            withContext(NonCancellable + Dispatchers.IO) { changes.added.forEach { it.delete() } }
            throw when (e) {
                is CustomEventException, is CancellationException -> e
                is Exception, is OutOfMemoryError -> CustomEventException(Reason.COULD_NOT_SAVE, e)
                else -> e
            }
        }
    }

    /** Saves an event once its databases are built, so a failure before then leaves the old one untouched. */
    private suspend fun commit(event: CustomEvent, changes: Changes, includeImages: Boolean, showing: Int? = null) {
        val needsImages = includeImages || !imageDatabaseFile(event.eventNumber).exists()
        val databases = withContext(Dispatchers.IO) { buildDatabases(event, needsImages) }
        val events = _events.value
        val updated = if (events.any { it.id == event.id }) {
            events.map { if (it.id == event.id) event else it }
        } else {
            events + event
        }
        try {
            save(updated, if (showing != null) event.id else _activeEventId.value, changes) {
                for ((built, file) in databases) move(built, file)
            }
        } finally {
            withContext(NonCancellable + Dispatchers.IO) { databases.forEach { (built, _) -> built.delete() } }
        }
        if (showing != null) pendingMapId = showing
        _revision.value += 1
    }

    private suspend fun remove(event: CustomEvent, changes: Changes) {
        event.maps.forEach { changes.obsolete(mapImageFile(it.filename)) }
        for (circle in event.circles) circle.cutImageFilename?.let { changes.obsolete(File(cutImagesDir, it)) }
        changes.obsolete(textDatabaseFile(event.eventNumber))
        changes.obsolete(imageDatabaseFile(event.eventNumber))
        val remaining = _events.value.filterNot { it.id == event.id }
        val activeID = _activeEventId.value.takeIf { it != event.id } ?: remaining.firstOrNull()?.id
        save(remaining, activeID, changes) {}
        _revision.value += 1
    }

    private suspend fun save(
        events: List<CustomEvent>,
        activeEventID: String?,
        changes: Changes,
        replaceDatabases: () -> Unit
    ) = withContext(NonCancellable) {
        writeManifest(events, activeEventID)
        _events.value = events
        _activeEventId.value = activeEventID
        withContext(Dispatchers.IO) {
            replaceDatabases()
            changes.obsolete.forEach { it.delete() }
        }
    }

    /** Builds an event's databases beside the ones in use, paired with the files they replace. */
    private fun buildDatabases(event: CustomEvent, includeImages: Boolean): List<Pair<File, File>> {
        val text = textDatabaseFile(event.eventNumber)
        val images = imageDatabaseFile(event.eventNumber)
        val builtText = File(databasesDir, ".${text.name}$BUILDING_SUFFIX")
        val builtImages = File(databasesDir, ".${images.name}$BUILDING_SUFFIX")
        try {
            CustomEventDatabaseBuilder.writeTextDatabase(event, builtText)
            if (!includeImages) return listOf(builtText to text)
            CustomEventDatabaseBuilder.writeImageDatabase(event, mapImagesDir, cutImagesDir, builtImages)
            return listOf(builtText to text, builtImages to images)
        } catch (e: Exception) {
            builtText.delete()
            builtImages.delete()
            throw e
        }
    }

    /** A database that cannot be replaced is removed instead, and built again when the event is opened. */
    private fun move(built: File, file: File) {
        if (built.renameTo(file)) return
        file.delete()
        built.delete()
    }

    private suspend fun updateSharing(eventId: String, update: (CustomEvent) -> CustomEvent) = mutex.withLock {
        _events.value = _events.value.map { if (it.id == eventId) update(it) else it }
        writeManifest(_events.value)
    }

    private suspend fun writeMapImage(bitmap: Bitmap, width: Int, height: Int, file: File) =
        withContext(Dispatchers.IO) {
            try {
                CustomEventDatabaseBuilder.writeOpaquePng(bitmap, width, height, file)
            } finally {
                bitmap.recycle()
            }
        }

    private fun mapImageFile(filename: String) = File(mapImagesDir, "$filename.png")

    private fun newMapFilename() = "CMAP_${UUID.randomUUID().toString().replace("-", "")}"

    private fun newCutFilename(eventNumber: Int, circleID: Int) =
        "CUT_${eventNumber}_${circleID}_${UUID.randomUUID().toString().take(8)}.jpg"

    private fun takeEventNumber(): Int = nextEventNumber++

    /** A build left behind means a save was cut short, so the database it was replacing may be out of date. */
    private fun discardInterruptedDatabases() {
        databasesDir.listFiles { file -> file.name.endsWith(BUILDING_SUFFIX) }?.forEach { built ->
            File(databasesDir, built.name.removePrefix(".").removeSuffix(BUILDING_SUFFIX)).delete()
            built.delete()
        }
    }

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

    private suspend fun writeManifest(
        events: List<CustomEvent>,
        activeEventID: String? = _activeEventId.value
    ) = withContext(NonCancellable + Dispatchers.IO) {
        val manifest = Manifest(events, activeEventID, nextEventNumber)
        val written = File(rootDir, ".custom_events.json.tmp")
        val isSaved = runCatching {
            written.outputStream().use {
                it.write(json.encodeToString(manifest).toByteArray())
                it.fd.sync()
            }
            written.renameTo(manifestFile)
        }.getOrDefault(false)
        if (!isSaved) throw CustomEventException(Reason.COULD_NOT_SAVE)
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
