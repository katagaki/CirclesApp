package com.tsubuzaki.circlesgo.customevents.sharing

import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.MapSource
import com.tsubuzaki.circlesgo.customevents.SharedMapImportRequest
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.InputStream
import java.util.UUID

/** One shared map being opened, checked and imported. Nothing is saved until [import]. */
class SharedMapImport(
    private val request: SharedMapImportRequest,
    private val customEvents: CustomEventStore,
    private val relay: MapRelayClient,
    private val workingDirectory: File,
    private val openFile: (Uri) -> InputStream?
) {
    enum class Choice { UPDATE, NEW_EVENT }

    var shared by mutableStateOf<SharedMapPackage?>(null)
        private set
    var listing by mutableStateOf<SharedMapManifest?>(null)
        private set
    var isBusy by mutableStateOf(true)
        private set
    var isImporting by mutableStateOf(false)
        private set
    var hasNoMatch by mutableStateOf(false)
        private set
    var error by mutableStateOf<Int?>(null)
        private set
    var choice by mutableStateOf<Choice?>(null)

    private val directory = File(workingDirectory, UUID.randomUUID().toString())
    private var images: Map<Int, File> = emptyMap()

    val name: String? get() = listing?.name ?: shared?.name
    val matchedCount: Int get() = shared?.maps?.size ?: 0
    val existing: CustomEvent? get() = (listing?.id ?: shared?.shareID)?.let(customEvents::eventSharedAs)

    fun status(existing: CustomEvent): SharedMapStatus? = shared?.let { SharedMapStatus.of(it, existing) }

    fun canImport(existing: CustomEvent?): Boolean {
        val shared = shared ?: return false
        if (isBusy || isImporting) return false
        return existing == null || choice == Choice.NEW_EVENT || (choice == Choice.UPDATE && shared.isComplete)
    }

    suspend fun load() {
        isBusy = true
        error = null
        try {
            withContext(Dispatchers.IO) { workingDirectory.deleteRecursively() }
            when (request) {
                is SharedMapImportRequest.FileUri -> shared = SharedMapPackage.read(open(request.uri), directory)
                is SharedMapImportRequest.MapLink ->
                    shared = SharedMapPackage.read(relay.download(request.address).inputStream(), directory)
                is SharedMapImportRequest.Gallery -> {
                    val listing = relay.galleryMap(request.id)
                    this.listing = listing
                    val maps = customEvents.eventSharedAs(listing.id)?.maps.orEmpty()
                    if (maps.isNotEmpty()) addMatches(listing, maps.map(customEvents::mapSource))
                }
            }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            error = CustomEventException.message(e, Reason.UNREADABLE)
        } finally {
            isBusy = false
        }
    }

    /** Adds the published maps that the user's own copies of the official map show. */
    suspend fun match(sources: List<MapSource>) {
        val listing = listing ?: return
        isBusy = true
        hasNoMatch = false
        error = null
        try {
            hasNoMatch = !addMatches(listing, sources)
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            error = CustomEventException.message(e, Reason.UNREADABLE)
        } finally {
            isBusy = false
        }
    }

    suspend fun import(): Boolean {
        val shared = shared ?: return false
        val existing = existing
        if (!canImport(existing)) return false
        val destination = if (existing != null && choice == Choice.UPDATE) {
            SharedMapDestination.Update(existing.id, SharedMapStatus.of(shared, existing))
        } else {
            SharedMapDestination.NewEvent
        }
        isImporting = true
        error = null
        return try {
            customEvents.importSharedPackage(shared, destination)
            true
        } catch (e: CustomEventException) {
            error = e.reason.message
            false
        } finally {
            isImporting = false
        }
    }

    fun discard() {
        directory.deleteRecursively()
    }

    private suspend fun addMatches(listing: SharedMapManifest, sources: List<MapSource>): Boolean {
        val found = GalleryMapMatcher(listing.maps, directory).match(sources)
        if (found.isEmpty()) return false
        images = images + found
        shared = SharedMapPackage.gallery(listing, images, directory)
        return true
    }

    private suspend fun open(uri: Uri): InputStream = withContext(Dispatchers.IO) {
        runCatching { openFile(uri) }.getOrNull() ?: throw CustomEventException(Reason.UNREADABLE)
    }
}
