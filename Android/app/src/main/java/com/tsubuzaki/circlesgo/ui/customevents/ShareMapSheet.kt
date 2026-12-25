package com.tsubuzaki.circlesgo.ui.customevents

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.sharing.MapRelayClient
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapManifest
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapPackage
import kotlinx.coroutines.launch
import java.io.File

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShareMapSheet(
    eventId: String,
    customEvents: CustomEventStore,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val events by customEvents.events.collectAsState()
    val event = events.firstOrNull { it.id == eventId } ?: return

    var includesCircles by remember { mutableStateOf(false) }
    var isBusy by remember { mutableStateOf(false) }
    var statusMessage by remember { mutableStateOf<String?>(null) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var gallerySourceUrl by remember { mutableStateOf("") }
    var galleryStatus by remember(event.galleryEntry) { mutableStateOf(event.galleryEntry?.status) }

    val hasAnySpaces = event.maps.any { it.spaces.isNotEmpty() }

    LaunchedEffect(event.galleryEntry?.id) {
        val entry = event.galleryEntry ?: return@LaunchedEffect
        val liveStatus = runCatching { MapRelayClient.fetchGalleryStatus(context, entry) }.getOrNull()
        if (liveStatus != null) {
            galleryStatus = liveStatus
            customEvents.setGalleryEntry(event.id, entry.copy(status = liveStatus))
        }
    }

    ModalBottomSheet(
        onDismissRequest = { if (!isBusy) onDismiss() },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 24.dp, end = 12.dp, bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = stringResource(R.string.custom_events_share_title),
                        style = MaterialTheme.typography.headlineSmall,
                        fontWeight = FontWeight.Bold
                    )
                    Text(
                        text = event.name,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                IconButton(onClick = { if (!isBusy) onDismiss() }) {
                    Icon(
                        imageVector = Icons.Default.Close,
                        contentDescription = stringResource(R.string.close)
                    )
                }
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f, fill = false)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                if (event.circles.isNotEmpty()) {
                    Surface(
                        shape = RoundedCornerShape(16.dp),
                        color = MaterialTheme.colorScheme.surfaceContainerHigh,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                text = stringResource(R.string.custom_events_share_include_circles, event.circles.size),
                                style = MaterialTheme.typography.bodyLarge,
                                modifier = Modifier.weight(1f)
                            )
                            Switch(
                                checked = includesCircles,
                                onCheckedChange = { includesCircles = it },
                                enabled = !isBusy
                            )
                        }
                    }
                }

                // 1. Export .circlesmap file
                Surface(
                    shape = RoundedCornerShape(16.dp),
                    color = MaterialTheme.colorScheme.surfaceContainerHigh,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text(
                            text = stringResource(R.string.custom_events_share_file_title),
                            style = MaterialTheme.typography.titleSmall,
                            fontWeight = FontWeight.SemiBold
                        )
                        Button(
                            onClick = {
                                if (isBusy) return@Button
                                isBusy = true
                                errorMessage = null
                                statusMessage = null
                                scope.launch {
                                    try {
                                        val safeName = event.name.replace(Regex("[^A-Za-z0-9\\u3040-\\u30FF\\u4E00-\\u9FFF _-]"), "_")
                                            .trim().ifEmpty { "event" }
                                        val outFile = File(File(context.cacheDir, "shared_maps"), "$safeName.circlesmap")
                                        SharedMapPackage.writeToFile(
                                            event = event,
                                            includesCircles = includesCircles,
                                            mapImagesDir = customEvents.mapImagesDir,
                                            cutImagesDir = customEvents.cutImagesDir,
                                            outputFile = outFile
                                        )
                                        val uri = FileProvider.getUriForFile(
                                            context,
                                            "${context.packageName}.fileprovider",
                                            outFile
                                        )
                                        val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                            type = "application/octet-stream"
                                            putExtra(Intent.EXTRA_STREAM, uri)
                                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                        }
                                        context.startActivity(
                                            Intent.createChooser(shareIntent, event.name)
                                        )
                                    } catch (e: Exception) {
                                        errorMessage = e.message
                                    } finally {
                                        isBusy = false
                                    }
                                }
                            },
                            enabled = !isBusy,
                            shape = RoundedCornerShape(24.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Icon(Icons.Outlined.Share, contentDescription = null, modifier = Modifier.size(18.dp))
                            Spacer(modifier = Modifier.width(8.dp))
                            Text(stringResource(R.string.custom_events_share_export_file))
                        }
                    }
                }

                // 2. Expiring encrypted map link
                Surface(
                    shape = RoundedCornerShape(16.dp),
                    color = MaterialTheme.colorScheme.surfaceContainerHigh,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text(
                            text = stringResource(R.string.custom_events_share_link_title),
                            style = MaterialTheme.typography.titleSmall,
                            fontWeight = FontWeight.SemiBold
                        )
                        val existingLink = event.sharedLink
                        if (existingLink != null) {
                            val linkUrl = MapRelayClient.shareLinkUrl(existingLink)
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                OutlinedButton(
                                    onClick = {
                                        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                                        cm.setPrimaryClip(ClipData.newPlainText(event.name, linkUrl))
                                        statusMessage = context.getString(R.string.custom_events_share_link_copied)
                                    },
                                    modifier = Modifier.weight(1f)
                                ) {
                                    Icon(Icons.Outlined.ContentCopy, contentDescription = null, modifier = Modifier.size(16.dp))
                                    Spacer(modifier = Modifier.width(6.dp))
                                    Text(stringResource(R.string.custom_events_share_copy_link))
                                }
                                OutlinedButton(
                                    onClick = {
                                        if (isBusy) return@OutlinedButton
                                        isBusy = true
                                        errorMessage = null
                                        scope.launch {
                                            try {
                                                val updated = MapRelayClient.uploadMapLink(
                                                    context, event, includesCircles,
                                                    customEvents.mapImagesDir, customEvents.cutImagesDir,
                                                    existingLink
                                                )
                                                customEvents.setSharedLink(event.id, updated)
                                                statusMessage = context.getString(R.string.custom_events_share_link_updated)
                                            } catch (e: Exception) {
                                                errorMessage = e.message
                                            } finally {
                                                isBusy = false
                                            }
                                        }
                                    },
                                    enabled = !isBusy,
                                    modifier = Modifier.weight(1f)
                                ) {
                                    Text(stringResource(R.string.custom_events_share_update_link))
                                }
                            }
                            TextButton(
                                onClick = {
                                    if (isBusy) return@TextButton
                                    isBusy = true
                                    scope.launch {
                                        runCatching { MapRelayClient.deleteMapLink(context, existingLink) }
                                        customEvents.setSharedLink(event.id, null)
                                        isBusy = false
                                    }
                                },
                                enabled = !isBusy
                            ) {
                                Icon(Icons.Outlined.Delete, contentDescription = null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(16.dp))
                                Spacer(modifier = Modifier.width(6.dp))
                                Text(stringResource(R.string.custom_events_share_remove_link), color = MaterialTheme.colorScheme.error)
                            }
                        } else {
                            OutlinedButton(
                                onClick = {
                                    if (isBusy) return@OutlinedButton
                                    isBusy = true
                                    errorMessage = null
                                    scope.launch {
                                        try {
                                            val link = MapRelayClient.uploadMapLink(
                                                context, event, includesCircles,
                                                customEvents.mapImagesDir, customEvents.cutImagesDir,
                                                null
                                            )
                                            customEvents.setSharedLink(event.id, link)
                                            statusMessage = context.getString(R.string.custom_events_share_link_created)
                                        } catch (e: Exception) {
                                            errorMessage = e.message
                                        } finally {
                                            isBusy = false
                                        }
                                    }
                                },
                                enabled = !isBusy,
                                shape = RoundedCornerShape(24.dp),
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Icon(Icons.Outlined.Link, contentDescription = null, modifier = Modifier.size(18.dp))
                                Spacer(modifier = Modifier.width(8.dp))
                                Text(stringResource(R.string.custom_events_share_create_link))
                            }
                        }
                    }
                }

                // 3. Community Map Gallery
                Surface(
                    shape = RoundedCornerShape(16.dp),
                    color = MaterialTheme.colorScheme.surfaceContainerHigh,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text(
                            text = stringResource(R.string.custom_events_gallery_publish_title),
                            style = MaterialTheme.typography.titleSmall,
                            fontWeight = FontWeight.SemiBold
                        )
                        Text(
                            text = stringResource(R.string.custom_events_gallery_publish_hint),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        OutlinedTextField(
                            value = gallerySourceUrl,
                            onValueChange = { gallerySourceUrl = it },
                            label = { Text(stringResource(R.string.custom_events_gallery_source_url)) },
                            singleLine = true,
                            enabled = !isBusy,
                            modifier = Modifier.fillMaxWidth()
                        )
                        val existingEntry = event.galleryEntry
                        if (existingEntry != null && galleryStatus != null) {
                            Text(
                                text = stringResource(R.string.custom_events_gallery_status_format, galleryStatus!!),
                                style = MaterialTheme.typography.labelLarge,
                                color = MaterialTheme.colorScheme.primary
                            )
                        }
                        OutlinedButton(
                            onClick = {
                                if (isBusy) return@OutlinedButton
                                isBusy = true
                                errorMessage = null
                                scope.launch {
                                    try {
                                        val eventDateIso = SharedMapManifest.formatIsoDate(
                                            event.days.firstOrNull()?.epochMillis ?: System.currentTimeMillis()
                                        )
                                        val entry = MapRelayClient.publishToGallery(
                                            context = context,
                                            event = event,
                                            sourceUrl = gallerySourceUrl,
                                            eventDateIso = eventDateIso,
                                            mapImagesDir = customEvents.mapImagesDir,
                                            existing = existingEntry
                                        )
                                        customEvents.setGalleryEntry(event.id, entry)
                                        galleryStatus = entry.status
                                        statusMessage = context.getString(R.string.custom_events_gallery_submitted)
                                    } catch (e: Exception) {
                                        errorMessage = e.message
                                    } finally {
                                        isBusy = false
                                    }
                                }
                            },
                            enabled = !isBusy && hasAnySpaces && gallerySourceUrl.startsWith("https://"),
                            shape = RoundedCornerShape(24.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Icon(Icons.Outlined.Public, contentDescription = null, modifier = Modifier.size(18.dp))
                            Spacer(modifier = Modifier.width(8.dp))
                            Text(
                                stringResource(
                                    if (existingEntry != null) R.string.custom_events_gallery_submit_update
                                    else R.string.custom_events_gallery_submit
                                )
                            )
                        }
                        if (existingEntry != null) {
                            TextButton(
                                onClick = {
                                    if (isBusy) return@TextButton
                                    isBusy = true
                                    scope.launch {
                                        runCatching { MapRelayClient.withdrawFromGallery(context, existingEntry) }
                                        customEvents.setGalleryEntry(event.id, null)
                                        galleryStatus = null
                                        isBusy = false
                                    }
                                },
                                enabled = !isBusy
                            ) {
                                Icon(Icons.Outlined.Delete, contentDescription = null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(16.dp))
                                Spacer(modifier = Modifier.width(6.dp))
                                Text(stringResource(R.string.custom_events_gallery_remove), color = MaterialTheme.colorScheme.error)
                            }
                        }
                    }
                }

                if (isBusy) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.Center
                    ) {
                        CircularProgressIndicator(modifier = Modifier.size(24.dp), strokeWidth = 2.dp)
                    }
                }

                statusMessage?.let { msg ->
                    Text(
                        text = msg,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.primary
                    )
                }

                errorMessage?.let { err ->
                    Text(
                        text = err,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.error
                    )
                }
            }
        }
    }
}
