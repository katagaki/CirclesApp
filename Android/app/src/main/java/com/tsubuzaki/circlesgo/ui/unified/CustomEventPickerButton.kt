package com.tsubuzaki.circlesgo.ui.unified

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.ExpandMore
import androidx.compose.material.icons.outlined.FileOpen
import androidx.compose.material.icons.outlined.Map
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import kotlinx.coroutines.launch

@Composable
fun CustomEventPickerButton(
    customEvents: CustomEventStore,
    onImportMapClick: () -> Unit,
    onImportPackageClick: () -> Unit = {},
    onShareEventClick: (eventId: String) -> Unit = {},
    onBrowseGalleryClick: () -> Unit
) {
    val events by customEvents.events.collectAsState()
    val activeEventId by customEvents.activeEventId.collectAsState()
    val activeEvent = events.firstOrNull { it.id == activeEventId } ?: events.firstOrNull()
    var expanded by remember { mutableStateOf(false) }
    var pendingDelete by remember { mutableStateOf<CustomEvent?>(null) }
    val scope = rememberCoroutineScope()

    Box {
        TextButton(
            modifier = Modifier.clip(CircleShape),
            onClick = { expanded = true }
        ) {
            if (activeEvent != null) {
                Text(
                    text = activeEvent.name,
                    fontSize = 17.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    color = MaterialTheme.colorScheme.onPrimaryContainer
                )
            } else {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = Icons.Outlined.Map,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.onPrimaryContainer,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = stringResource(R.string.custom_events_select_map),
                        fontSize = 16.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        color = MaterialTheme.colorScheme.onPrimaryContainer
                    )
                    Spacer(modifier = Modifier.width(4.dp))
                    Icon(
                        imageVector = Icons.Outlined.ExpandMore,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.onPrimaryContainer,
                        modifier = Modifier.size(18.dp)
                    )
                }
            }
        }

        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            for (event in events) {
                val isSelected = event.id == activeEvent?.id
                DropdownMenuItem(
                    text = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                text = event.name,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.weight(1f, fill = false)
                            )
                            if (isSelected) {
                                Spacer(modifier = Modifier.width(8.dp))
                                Text("✓", fontSize = 12.sp)
                            }
                        }
                    },
                    trailingIcon = {
                        IconButton(
                            onClick = {
                                expanded = false
                                pendingDelete = event
                            },
                            modifier = Modifier.size(32.dp)
                        ) {
                            Icon(
                                imageVector = Icons.Outlined.Delete,
                                contentDescription = stringResource(R.string.delete),
                                tint = MaterialTheme.colorScheme.error,
                                modifier = Modifier.size(18.dp)
                            )
                        }
                    },
                    onClick = {
                        customEvents.selectEvent(event.id)
                        expanded = false
                    }
                )
            }

            if (events.isNotEmpty()) {
                HorizontalDivider()
            }

            if (activeEvent != null) {
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.custom_events_share_title)) },
                    leadingIcon = {
                        Icon(imageVector = Icons.Outlined.Share, contentDescription = null)
                    },
                    onClick = {
                        expanded = false
                        onShareEventClick(activeEvent.id)
                    }
                )
            }

            DropdownMenuItem(
                text = { Text(stringResource(R.string.custom_events_import_map)) },
                leadingIcon = {
                    Icon(imageVector = Icons.Outlined.Add, contentDescription = null)
                },
                onClick = {
                    expanded = false
                    onImportMapClick()
                }
            )
            DropdownMenuItem(
                text = { Text(stringResource(R.string.custom_events_import_package)) },
                leadingIcon = {
                    Icon(imageVector = Icons.Outlined.FileOpen, contentDescription = null)
                },
                onClick = {
                    expanded = false
                    onImportPackageClick()
                }
            )
            DropdownMenuItem(
                text = { Text(stringResource(R.string.custom_events_browse_gallery)) },
                leadingIcon = {
                    Icon(imageVector = Icons.Outlined.Public, contentDescription = null)
                },
                onClick = {
                    expanded = false
                    onBrowseGalleryClick()
                }
            )
        }
    }

    pendingDelete?.let { target ->
        AlertDialog(
            onDismissRequest = { pendingDelete = null },
            title = { Text(stringResource(R.string.custom_events_delete_event_title)) },
            text = { Text(stringResource(R.string.custom_events_delete_event_message, target.name)) },
            confirmButton = {
                TextButton(onClick = {
                    pendingDelete = null
                    scope.launch { customEvents.deleteEvent(target.id) }
                }) {
                    Text(
                        text = stringResource(R.string.delete),
                        color = MaterialTheme.colorScheme.error
                    )
                }
            },
            dismissButton = {
                TextButton(onClick = { pendingDelete = null }) {
                    Text(stringResource(R.string.cancel))
                }
            }
        )
    }
}
