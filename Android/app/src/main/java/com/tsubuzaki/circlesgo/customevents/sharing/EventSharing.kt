package com.tsubuzaki.circlesgo.customevents.sharing

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import java.io.File
import java.time.LocalDate

/** Shares one event. A record of a shared copy is only dropped once the relay no longer has it. */
class EventSharing(
    private val eventID: String,
    private val customEvents: CustomEventStore,
    private val relay: MapRelayClient
) {
    var isBusy by mutableStateOf(false)
        private set
    var message by mutableStateOf<Int?>(null)
        private set
    var error by mutableStateOf<Int?>(null)
        private set

    private val event: CustomEvent?
        get() = customEvents.events.value.firstOrNull { it.id == eventID }

    suspend fun exportFile(includesCircles: Boolean, directory: File): File? = run { event ->
        val name = event.name.replace(Regex("[^\\p{L}\\p{N} _-]"), "_").trim().take(80).ifEmpty { "event" }
        val file = File(directory, "$name.circlesmap")
        withContext(Dispatchers.IO) {
            try {
                directory.mkdirs()
                file.outputStream().use { writer(event).write(includesCircles, it) }
            } catch (e: Exception) {
                file.delete()
                throw e
            }
        }
        file
    }

    suspend fun uploadLink(includesCircles: Boolean) = run { event ->
        val existing = event.sharedLink?.takeUnless { it.isExpired }
        val file = writer(event).write(includesCircles)
        withContext(NonCancellable) {
            customEvents.setSharedLink(eventID, relay.upload(file, existing))
        }
        message = if (existing == null) {
            R.string.custom_events_share_link_created
        } else {
            R.string.custom_events_share_link_updated
        }
    }

    suspend fun removeLink() = run { event ->
        val link = event.sharedLink ?: return@run
        withContext(NonCancellable) {
            relay.delete(link)
            customEvents.setSharedLink(eventID, null)
        }
    }

    suspend fun publish(source: String, eventDate: LocalDate) = run { event ->
        val date = eventDate.toString()
        val listing = writer(event).writeGalleryListing(source, date)
        withContext(NonCancellable) {
            customEvents.setGalleryEntry(eventID, relay.publish(listing, source.trim(), date, event.galleryEntry))
        }
        message = R.string.custom_events_gallery_submitted
    }

    suspend fun withdraw() = run { event ->
        val entry = event.galleryEntry ?: return@run
        withContext(NonCancellable) {
            relay.withdraw(entry)
            customEvents.setGalleryEntry(eventID, null)
        }
    }

    /** Leaves the entry as it was when its status cannot be read. */
    suspend fun refreshGalleryStatus() {
        val entry = event?.galleryEntry ?: return
        val updated = try {
            entry.copy(status = relay.galleryStatus(entry))
        } catch (e: CustomEventException) {
            if (e.reason != Reason.LINK_NOT_FOUND) return
            null
        }
        if (isBusy || event?.galleryEntry != entry || updated == entry) return
        try {
            customEvents.setGalleryEntry(eventID, updated)
        } catch (e: CustomEventException) {
            error = e.reason.message
        }
    }

    fun linkURL(event: CustomEvent): String? = event.sharedLink?.takeUnless { it.isExpired }?.let(relay::url)

    fun reportCopied() {
        error = null
        message = R.string.custom_events_share_link_copied
    }

    private fun writer(event: CustomEvent) =
        SharedMapWriter(event, customEvents.mapImagesDir, customEvents.cutImagesDir)

    private suspend fun <T> run(block: suspend (CustomEvent) -> T): T? {
        val event = event
        if (isBusy || event == null) return null
        isBusy = true
        message = null
        error = null
        return try {
            block(event)
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            error = CustomEventException.message(e, Reason.COULD_NOT_WRITE)
            null
        } finally {
            isBusy = false
        }
    }
}
