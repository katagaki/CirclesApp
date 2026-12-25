package com.tsubuzaki.circlesgo.ui.unified

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Edit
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.CustomMap
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.UserSelections
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable
fun CustomMapPickerButton(
    customEvents: CustomEventStore,
    database: CatalogDatabase,
    selections: UserSelections,
    onEditMapClick: (eventId: String, mapId: Int) -> Unit = { _, _ -> }
) {
    val events by customEvents.events.collectAsState()
    val activeEventId by customEvents.activeEventId.collectAsState()
    val activeEvent = events.firstOrNull { it.id == activeEventId } ?: events.firstOrNull()
    val selectedMap by selections.map.collectAsState()
    var expanded by remember { mutableStateOf(false) }
    var pendingDelete by remember { mutableStateOf<CustomMap?>(null) }
    val scope = rememberCoroutineScope()

    if (activeEvent == null || activeEvent.maps.isEmpty()) return

    val currentCustomMap = activeEvent.maps.firstOrNull { it.id == selectedMap?.id }
        ?: activeEvent.maps.first()

    Box {
        TextButton(
            modifier = Modifier
                .clip(CircleShape)
                .background(MaterialTheme.colorScheme.primary)
                .padding(horizontal = 4.dp),
            onClick = { expanded = true }
        ) {
            Text(
                text = currentCustomMap.hallName,
                color = Color.White,
                fontSize = 17.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(horizontal = 4.dp)
            )
        }

        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            for (map in activeEvent.maps) {
                val isSelected = map.id == currentCustomMap.id
                DropdownMenuItem(
                    text = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f, fill = false)) {
                                Text(
                                    text = map.hallName,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    text = customEvents.dayLabel(map.dayID, activeEvent),
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    maxLines = 1
                                )
                            }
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
                                pendingDelete = map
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
                        expanded = false
                        scope.launch {
                            val (dates, maps) = withContext(Dispatchers.IO) {
                                database.dates() to database.maps()
                            }
                            dates.firstOrNull { it.id == map.dayID }?.let { selections.setDate(it) }
                            maps.firstOrNull { it.id == map.id }?.let { selections.setMap(it) }
                        }
                    }
                )
            }
            HorizontalDivider()
            DropdownMenuItem(
                text = { Text(stringResource(R.string.custom_events_editor_title)) },
                leadingIcon = {
                    Icon(imageVector = Icons.Outlined.Edit, contentDescription = null)
                },
                onClick = {
                    expanded = false
                    onEditMapClick(activeEvent.id, currentCustomMap.id)
                }
            )
        }
    }

    pendingDelete?.let { target ->
        AlertDialog(
            onDismissRequest = { pendingDelete = null },
            title = { Text(stringResource(R.string.custom_events_delete_map_title)) },
            text = { Text(stringResource(R.string.custom_events_delete_map_message, target.hallName)) },
            confirmButton = {
                TextButton(onClick = {
                    pendingDelete = null
                    scope.launch { customEvents.deleteMap(activeEvent.id, target.id) }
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
