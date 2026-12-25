package com.tsubuzaki.circlesgo.ui.unified

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketDate
import com.tsubuzaki.circlesgo.database.tables.ComiketMap
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.shared.LocalAuthenticator
import com.tsubuzaki.circlesgo.ui.shared.LocalCustomEventStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
fun UnifiedControl(
    database: CatalogDatabase,
    selections: UserSelections,
    onImportMapClick: () -> Unit = {},
    onImportPackageClick: () -> Unit = {},
    onShareEventClick: (eventId: String) -> Unit = {},
    onBrowseGalleryClick: () -> Unit = {},
    onEditMapClick: (eventId: String, mapId: Int) -> Unit = { _, _ -> }
) {
    val authenticator = LocalAuthenticator.current
    val isUsingWithoutAccount by authenticator.isUsingWithoutAccount.collectAsState()
    val customEvents = LocalCustomEventStore.current
    val selectedDate by selections.date.collectAsState()
    val selectedMap by selections.map.collectAsState()
    val isCorporate by selections.isCorporate.collectAsState()
    val corporateLoadCount by database.corporate.loadCount.collectAsState()
    val isCorporateAvailable = remember(corporateLoadCount) { database.corporate.hasData }

    if (isUsingWithoutAccount && customEvents != null) {
        val customEventList by customEvents.events.collectAsState()
        val activeEventId by customEvents.activeEventId.collectAsState()
        val activeEvent = customEventList.firstOrNull { it.id == activeEventId } ?: customEventList.firstOrNull()

        CustomEventPickerButton(
            customEvents = customEvents,
            onImportMapClick = onImportMapClick,
            onImportPackageClick = onImportPackageClick,
            onShareEventClick = onShareEventClick,
            onBrowseGalleryClick = onBrowseGalleryClick
        )
        if (activeEvent != null && activeEvent.maps.isNotEmpty() && selectedMap != null) {
            Spacer(modifier = Modifier.width(8.dp))
            CustomMapPickerButton(
                customEvents = customEvents,
                database = database,
                selections = selections,
                onEditMapClick = onEditMapClick
            )
        }
    } else if (selectedDate != null && selectedMap != null) {
        DatePickerButton(
            selectedDate = selectedDate,
            database = database,
            isEnabled = !isCorporate,
            onDateSelected = { selections.setDate(it) }
        )
        Spacer(modifier = Modifier.width(8.dp))
        HallPickerButton(
            selectedMap = selectedMap,
            database = database,
            isCorporateAvailable = isCorporateAvailable,
            isCorporateSelected = isCorporate,
            onCorporateSelected = { selections.setIsCorporate(true) },
            onMapSelected = { selections.setMap(it) }
        )
    }
}

@Composable
private fun DatePickerButton(
    selectedDate: ComiketDate?,
    database: CatalogDatabase,
    isEnabled: Boolean,
    onDateSelected: (ComiketDate) -> Unit
) {
    var expanded by remember { mutableStateOf(false) }
    // Keyed on the database load count so the picker refreshes when the
    // active event changes
    val commonImagesLoadCount by database.commonImagesLoadCount.collectAsState()
    val dates by produceState(emptyList(), commonImagesLoadCount) {
        value = withContext(Dispatchers.IO) { database.dates() }
    }

    // The menu anchors to its parent layout, so keep it in a box around the
    // button instead of letting it align to the whole toolbar
    Box {
        TextButton(
            modifier = Modifier
                .clip(CircleShape)
                .alpha(if (isEnabled) 1f else 0.4f),
            enabled = isEnabled,
            onClick = { expanded = true }
        ) {
            Text(
                text = selectedDate?.let { stringResource(R.string.day_format, it.id) }
                    ?: stringResource(R.string.no_day),
                fontSize = 17.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                color = MaterialTheme.colorScheme.onPrimaryContainer
            )
        }

        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            for (date in dates) {
                DropdownMenuItem(
                    text = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.day_format, date.id))
                            if (date == selectedDate) {
                                Spacer(modifier = Modifier.width(8.dp))
                                Text("✓", fontSize = 12.sp)
                            }
                        }
                    },
                    onClick = {
                        onDateSelected(date)
                        expanded = false
                    }
                )
            }
        }
    }
}

@Composable
private fun HallPickerButton(
    selectedMap: ComiketMap?,
    database: CatalogDatabase,
    isCorporateAvailable: Boolean,
    isCorporateSelected: Boolean,
    onCorporateSelected: () -> Unit,
    onMapSelected: (ComiketMap) -> Unit
) {
    var expanded by remember { mutableStateOf(false) }
    val commonImagesLoadCount by database.commonImagesLoadCount.collectAsState()
    val maps by produceState(emptyList(), commonImagesLoadCount) {
        value = withContext(Dispatchers.IO) { database.maps() }
    }
    val accentColor = if (isCorporateSelected) CORPORATE_COLOR else accentColorForMap(selectedMap)

    Box {
        TextButton(
            modifier = Modifier
                .clip(CircleShape)
                .background(accentColor)
                .padding(horizontal = 4.dp),
            onClick = { expanded = true },
        ) {
            Text(
                text = if (isCorporateSelected) {
                    stringResource(R.string.corporate)
                } else {
                    selectedMap?.name ?: stringResource(R.string.no_hall)
                },
                color = Color.White,
                fontSize = 17.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(horizontal = 4.dp)
            )
        }

        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            if (isCorporateAvailable) {
                DropdownMenuItem(
                    text = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.corporate))
                            if (isCorporateSelected) {
                                Spacer(modifier = Modifier.width(8.dp))
                                Text("✓", fontSize = 12.sp)
                            }
                        }
                    },
                    onClick = {
                        onCorporateSelected()
                        expanded = false
                    }
                )
            }
            for (map in maps) {
                DropdownMenuItem(
                    text = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(map.name)
                            if (map == selectedMap && !isCorporateSelected) {
                                Spacer(modifier = Modifier.width(8.dp))
                                Text("✓", fontSize = 12.sp)
                            }
                        }
                    },
                    onClick = {
                        onMapSelected(map)
                        expanded = false
                    }
                )
            }
        }
    }
}

val CORPORATE_COLOR = Color.Gray

private fun accentColorForMap(map: ComiketMap?): Color {
    if (map != null) {
        return when {
            map.name.startsWith("東") -> Color.hsv(358f, 0.77f, 0.78f)
            map.name.startsWith("西") -> Color.hsv(215f, 0.77f, 0.59f)
            map.name.startsWith("南") -> Color.hsv(120f, 0.56f, 0.47f)
            map.name.startsWith("会") -> Color.hsv(34f, 0.16f, 0.50f)
            else -> Color.Unspecified
        }
    }
    return Color.Unspecified
}
