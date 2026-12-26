package com.tsubuzaki.circlesgo.ui.customevents

import android.graphics.Bitmap
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.MapArea
import com.tsubuzaki.circlesgo.customevents.MapEditRequest
import com.tsubuzaki.circlesgo.customevents.RasterSpaceDetector
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MapEditorScreen(
    request: MapEditRequest,
    customEvents: CustomEventStore,
    onClose: () -> Unit
) {
    val scope = rememberCoroutineScope()
    val event = remember(request) { customEvents.events.value.firstOrNull { it.id == request.eventID } }
    val customMap = remember(request, event) { event?.maps?.firstOrNull { it.id == request.mapID } }

    var bitmap by remember { mutableStateOf<Bitmap?>(null) }
    var areas by remember(customMap) {
        mutableStateOf(
            customMap?.spaces?.map { MapArea.fromSpace(it, customMap.spaceSize) }.orEmpty()
        )
    }
    var selectedAreaId by remember { mutableStateOf<String?>(null) }
    var mode by remember { mutableStateOf(MapEditorMode.SELECT) }
    var isDetecting by remember { mutableStateOf(false) }
    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<Int?>(null) }

    LaunchedEffect(customMap) {
        val map = customMap ?: return@LaunchedEffect
        bitmap = withContext(Dispatchers.IO) { customEvents.mapImage(map) }
    }

    BackHandler(enabled = !isSaving) {
        if (selectedAreaId != null) {
            selectedAreaId = null
        } else {
            onClose()
        }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Text(customMap?.hallName ?: stringResource(R.string.custom_events_editor_title))
                },
                navigationIcon = {
                    IconButton(onClick = { if (!isSaving) onClose() }) {
                        Icon(
                            imageVector = Icons.Default.Close,
                            contentDescription = stringResource(R.string.close)
                        )
                    }
                },
                actions = {
                    TextButton(
                        enabled = !isSaving && !isDetecting && customMap != null,
                        onClick = {
                            isSaving = true
                            scope.launch {
                                try {
                                    customEvents.updateSpaces(request.eventID, request.mapID, areas)
                                    onClose()
                                } catch (e: CustomEventException) {
                                    errorMessage = e.reason.message
                                } finally {
                                    isSaving = false
                                }
                            }
                        }
                    ) {
                        Text(stringResource(R.string.save))
                    }
                }
            )
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
        ) {
            Box(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxSize(),
                contentAlignment = Alignment.Center
            ) {
                val bmp = bitmap
                if (bmp != null) {
                    MapEditorCanvas(
                        bitmap = bmp,
                        areas = areas,
                        selectedAreaId = selectedAreaId,
                        mode = mode,
                        onSelectArea = { selectedAreaId = it },
                        onAddArea = { rect ->
                            val newArea = MapArea(
                                rect = rect,
                                code = "",
                                name = "Area ${areas.size + 1}",
                                isChecked = true
                            )
                            areas = areas + newArea
                            selectedAreaId = newArea.id
                            mode = MapEditorMode.SELECT
                        }
                    )
                } else {
                    CircularProgressIndicator()
                }
            }

            errorMessage?.let {
                Text(
                    text = stringResource(it),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.error,
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)
                )
            }

            val selected = areas.firstOrNull { it.id == selectedAreaId }
            MapEditorPanel(
                areaCount = areas.size,
                selectedArea = selected,
                mode = mode,
                isDetecting = isDetecting,
                onModeChange = { mode = it },
                onUpdateSelected = { code, name ->
                    val targetId = selectedAreaId ?: return@MapEditorPanel
                    areas = areas.map { area ->
                        if (area.id == targetId) area.copy(code = code, name = name, isChecked = true)
                        else area
                    }
                },
                onDeleteSelected = {
                    val targetId = selectedAreaId ?: return@MapEditorPanel
                    areas = areas.filterNot { it.id == targetId }
                    selectedAreaId = null
                },
                onDetect = { kind ->
                    val bmp = bitmap ?: return@MapEditorPanel
                    isDetecting = true
                    errorMessage = null
                    scope.launch {
                        try {
                            areas = RasterSpaceDetector.detect(bmp, kind).areas
                            selectedAreaId = null
                        } catch (e: CancellationException) {
                            throw e
                        } catch (_: Exception) {
                            errorMessage = R.string.custom_events_detection_failed
                        } finally {
                            isDetecting = false
                        }
                    }
                }
            )
        }
    }
}
