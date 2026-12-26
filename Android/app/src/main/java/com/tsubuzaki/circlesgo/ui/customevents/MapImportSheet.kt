package com.tsubuzaki.circlesgo.ui.customevents

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalResources
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.MapImportDraft
import com.tsubuzaki.circlesgo.customevents.MapImportKind
import com.tsubuzaki.circlesgo.customevents.MapSource
import kotlinx.coroutines.launch
import java.time.LocalDate

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MapImportSheet(
    source: MapSource,
    customEvents: CustomEventStore,
    onDismiss: () -> Unit
) {
    val scope = rememberCoroutineScope()
    var eventName by remember { mutableStateOf("") }
    var importKind by remember { mutableStateOf(MapImportKind.DOUJIN_BOOTHS) }
    var eventDate by remember { mutableStateOf(LocalDate.now()) }
    var attempt by remember { mutableIntStateOf(0) }
    var isSaving by remember { mutableStateOf(false) }
    var saveError by remember { mutableStateOf<Int?>(null) }
    val draft = remember(source) { MapImportDraft(source) }
    val resources = LocalResources.current

    LaunchedEffect(draft, importKind, attempt) {
        draft.detect(importKind) { resources.getString(R.string.custom_map_number_format, it) }
    }

    ModalBottomSheet(
        onDismissRequest = { if (!isSaving) onDismiss() },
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
                Text(
                    text = stringResource(R.string.custom_events_import_map),
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.weight(1f)
                )
                IconButton(onClick = { if (!isSaving) onDismiss() }) {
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
                    .padding(horizontal = 20.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                OutlinedTextField(
                    value = eventName,
                    onValueChange = { eventName = it },
                    label = { Text(stringResource(R.string.custom_events_event_name)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                EventDateField(
                    date = eventDate,
                    onDateChange = { eventDate = it },
                    enabled = !isSaving
                )

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    FilterChip(
                        selected = importKind == MapImportKind.DOUJIN_BOOTHS,
                        enabled = !isSaving,
                        onClick = { importKind = MapImportKind.DOUJIN_BOOTHS },
                        label = { Text(stringResource(R.string.custom_events_detect_booths)) }
                    )
                    FilterChip(
                        selected = importKind == MapImportKind.GENERAL_AREAS,
                        enabled = !isSaving,
                        onClick = { importKind = MapImportKind.GENERAL_AREAS },
                        label = { Text(stringResource(R.string.custom_events_detect_areas)) }
                    )
                }

                draft.pages.forEach { page ->
                    MapImportPageRow(page = page, hasFailed = draft.error != null, enabled = !isSaving)
                }

                val error = draft.error
                if (error != null) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = stringResource(error),
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.error,
                            modifier = Modifier.weight(1f)
                        )
                        TextButton(onClick = { attempt += 1 }) {
                            Text(stringResource(R.string.retry))
                        }
                    }
                } else if (draft.pages.isEmpty()) {
                    CircularProgressIndicator(modifier = Modifier.align(Alignment.CenterHorizontally))
                }

                saveError?.let {
                    Text(
                        text = stringResource(it),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.error
                    )
                }
            }

            Spacer(modifier = Modifier.height(16.dp))

            Button(
                onClick = {
                    if (isSaving) return@Button
                    isSaving = true
                    saveError = null
                    scope.launch {
                        try {
                            customEvents.importMaps(
                                eventId = null,
                                eventName = eventName,
                                pages = draft.importedPages(eventDate)
                            )
                            onDismiss()
                        } catch (e: CustomEventException) {
                            saveError = e.reason.message
                        } finally {
                            isSaving = false
                        }
                    }
                },
                enabled = !isSaving && draft.isReady,
                shape = RoundedCornerShape(26.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 20.dp)
                    .height(52.dp)
            ) {
                if (isSaving) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(20.dp),
                        strokeWidth = 2.dp,
                        color = MaterialTheme.colorScheme.onPrimary
                    )
                } else {
                    Text(
                        text = stringResource(R.string.custom_events_import_confirm),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }
}
