package com.tsubuzaki.circlesgo.ui.customevents

import android.graphics.Bitmap
import androidx.compose.foundation.Image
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
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.CustomMapSpaceBuilder
import com.tsubuzaki.circlesgo.customevents.ImportedMapPage
import com.tsubuzaki.circlesgo.customevents.MapDetectionResult
import com.tsubuzaki.circlesgo.customevents.MapImportKind
import com.tsubuzaki.circlesgo.customevents.RasterSpaceDetector
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MapImportSheet(
    pages: List<Bitmap>,
    customEvents: CustomEventStore,
    onDismiss: () -> Unit
) {
    val scope = rememberCoroutineScope()
    var eventName by remember { mutableStateOf("") }
    var importKind by remember { mutableStateOf(MapImportKind.DOUJIN_BOOTHS) }
    var detections by remember(pages) { mutableStateOf<List<MapDetectionResult?>>(List(pages.size) { null }) }
    var isDetecting by remember { mutableStateOf(true) }
    var isSaving by remember { mutableStateOf(false) }
    val defaultMapNamePrefix = stringResource(R.string.custom_map_number_format, 1).removeSuffix("1").trim()
    val pageNames = remember(pages) {
        mutableStateListOf<String>().apply {
            pages.indices.forEach { i -> add("$defaultMapNamePrefix ${i + 1}".trim()) }
        }
    }
    val dayLabel = stringResource(R.string.day_format, 1)

    LaunchedEffect(pages, importKind) {
        isDetecting = true
        detections = pages.map { bmp -> RasterSpaceDetector.detect(bmp, importKind) }
        isDetecting = false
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

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    FilterChip(
                        selected = importKind == MapImportKind.DOUJIN_BOOTHS,
                        onClick = { importKind = MapImportKind.DOUJIN_BOOTHS },
                        label = { Text(stringResource(R.string.custom_events_detect_booths)) }
                    )
                    FilterChip(
                        selected = importKind == MapImportKind.GENERAL_AREAS,
                        onClick = { importKind = MapImportKind.GENERAL_AREAS },
                        label = { Text(stringResource(R.string.custom_events_detect_areas)) }
                    )
                }

                pages.forEachIndexed { index, bitmap ->
                    val detectedCount = detections.getOrNull(index)?.areas?.size ?: 0
                    Surface(
                        shape = RoundedCornerShape(16.dp),
                        color = MaterialTheme.colorScheme.surfaceContainerHigh,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(12.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Image(
                                bitmap = bitmap.asImageBitmap(),
                                contentDescription = null,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .size(64.dp)
                                    .clip(RoundedCornerShape(10.dp))
                            )
                            Spacer(modifier = Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                OutlinedTextField(
                                    value = pageNames.getOrElse(index) { "" },
                                    onValueChange = { value ->
                                        if (index < pageNames.size) pageNames[index] = value
                                    },
                                    label = { Text(stringResource(R.string.custom_events_map_name)) },
                                    singleLine = true,
                                    modifier = Modifier.fillMaxWidth()
                                )
                                Text(
                                    text = if (isDetecting) {
                                        stringResource(R.string.custom_events_detecting)
                                    } else {
                                        stringResource(R.string.custom_events_spaces_count, detectedCount)
                                    },
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    modifier = Modifier.padding(top = 4.dp)
                                )
                            }
                        }
                    }
                }
            }

            Spacer(modifier = Modifier.height(16.dp))

            Button(
                onClick = {
                    if (isSaving) return@Button
                    isSaving = true
                    scope.launch {
                        var nextBlockId = 1
                        val importedPages = pages.mapIndexed { idx, bitmap ->
                            val result = detections.getOrNull(idx)
                            val builder = CustomMapSpaceBuilder(nextBlockId)
                            result?.areas?.forEach { area ->
                                val (blockName, spaceNumber) = area.identifier() ?: ("?" to 1)
                                builder.add(
                                    rect = area.rect,
                                    blockName = blockName,
                                    spaceNumber = spaceNumber,
                                    name = area.name,
                                    layoutTypeRaw = area.layoutTypeRaw
                                )
                            }
                            nextBlockId = builder.nextBlockID
                            ImportedMapPage(
                                bitmap = bitmap,
                                dayID = 1,
                                dayLabel = dayLabel,
                                hallName = pageNames.getOrElse(idx) { "" },
                                supportsSubspaces = importKind == MapImportKind.DOUJIN_BOOTHS,
                                spaceSize = result?.modalSpaceSize ?: 40,
                                spaces = builder.spaces
                            )
                        }
                        customEvents.importMaps(
                            eventId = null,
                            eventName = eventName,
                            pages = importedPages
                        )
                        isSaving = false
                        onDismiss()
                    }
                },
                enabled = !isSaving && pages.isNotEmpty(),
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
