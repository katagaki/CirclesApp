package com.tsubuzaki.circlesgo.ui.customevents

import android.net.Uri
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.sharing.EventSharing
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

@Composable
fun PublishMapSection(event: CustomEvent, sharing: EventSharing) {
    val scope = rememberCoroutineScope()
    val entry = event.galleryEntry
    var source by remember(event.id) { mutableStateOf(entry?.source.orEmpty()) }
    var eventDate by remember(event.id) { mutableStateOf(event.publishedDate) }
    val sourceUri = Uri.parse(source.trim())
    val canSubmit = sourceUri.scheme == "https" && !sourceUri.host.isNullOrEmpty() &&
        event.maps.any { it.spaces.isNotEmpty() }

    ShareSectionCard(title = stringResource(R.string.custom_events_gallery_publish_title)) {
        Text(
            text = stringResource(R.string.custom_events_gallery_publish_hint),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        OutlinedTextField(
            value = source,
            onValueChange = { source = it },
            label = { Text(stringResource(R.string.custom_events_gallery_source_url)) },
            singleLine = true,
            enabled = !sharing.isBusy,
            modifier = Modifier.fillMaxWidth()
        )
        EventDateField(date = eventDate, onDateChange = { eventDate = it }, enabled = !sharing.isBusy)
        if (entry != null) {
            val status = when (entry.status) {
                "approved" -> R.string.custom_events_gallery_status_approved
                "rejected" -> R.string.custom_events_gallery_status_rejected
                else -> R.string.custom_events_gallery_status_pending
            }
            Text(
                text = stringResource(R.string.custom_events_gallery_status_format, stringResource(status)),
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.primary
            )
        }
        OutlinedButton(
            onClick = { scope.launch { sharing.publish(source, eventDate) } },
            enabled = !sharing.isBusy && canSubmit,
            shape = RoundedCornerShape(24.dp),
            modifier = Modifier.fillMaxWidth()
        ) {
            Icon(Icons.Outlined.Public, contentDescription = null, modifier = Modifier.size(18.dp))
            Spacer(modifier = Modifier.width(8.dp))
            Text(
                stringResource(
                    if (entry != null) R.string.custom_events_gallery_submit_update
                    else R.string.custom_events_gallery_submit
                )
            )
        }
        if (entry != null) {
            RemoveSharedCopyButton(
                label = stringResource(R.string.custom_events_gallery_remove),
                enabled = !sharing.isBusy,
                onClick = { scope.launch { sharing.withdraw() } }
            )
        }
    }
}

private val CustomEvent.publishedDate: LocalDate
    get() = galleryEntry?.eventDate?.let { runCatching { LocalDate.parse(it) }.getOrNull() }
        ?: days.minOfOrNull { it.epochMillis }
            ?.let { Instant.ofEpochMilli(it).atZone(ZoneId.systemDefault()).toLocalDate() }
        ?: LocalDate.now()
