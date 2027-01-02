package com.tsubuzaki.circlesgo.ui.route

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.wayfinding.RouteDestination
import com.tsubuzaki.circlesgo.wayfinding.RoutePoint

@Composable
fun RouteOriginPicker(
    destination: RouteDestination,
    mapper: Mapper,
    sourceMapKey: String?,
    database: CatalogDatabase,
    selections: UserSelections,
    onDismiss: () -> Unit,
    onSelect: (RoutePoint) -> Unit
) {
    var originMap by remember(destination) { mutableStateOf<RouteOriginMap?>(null) }
    val sourceViewport = remember(destination) { mapper.viewport }
    val sourceWidth = remember(destination) { mapper.canvasWidth.value.value }
    var isLoading by remember(destination) { mutableStateOf(true) }
    var showDifferentFloor by remember(destination) { mutableStateOf(false) }
    val darken by selections.darkenMapInDarkMode.collectAsState()
    LaunchedEffect(destination) {
        originMap = RouteOriginMap.load(destination, database)
        isLoading = false
    }
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
    ) {
        val view = LocalView.current
        val lightSurface = MaterialTheme.colorScheme.surface.luminance() > 0.5f
        SideEffect {
            val window = (view.parent as? DialogWindowProvider)?.window ?: return@SideEffect
            WindowCompat.getInsetsController(window, view).apply {
                isAppearanceLightStatusBars = lightSurface
                isAppearanceLightNavigationBars = lightSurface
            }
        }
        Surface(modifier = Modifier.fillMaxSize()) {
            val map = originMap
            val mapName = if (destination is RouteDestination.Booth) stringResource(R.string.corporate) else map?.name
            val target = when (destination) {
                is RouteDestination.Circle -> with(destination.circle) { "${spaceName().orEmpty()} $circleName" }
                is RouteDestination.Booth -> with(destination.booth) { "$boothNumber $name" }
            }
            Column(Modifier.safeDrawingPadding()) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Default.Close, contentDescription = stringResource(R.string.cancel))
                    }
                    Column(Modifier.padding(horizontal = 8.dp)) {
                        Text(
                            stringResource(R.string.route_go_here_choose_origin),
                            style = MaterialTheme.typography.titleLarge
                        )
                        Text(
                            listOfNotNull(mapName, target).joinToString(" · "),
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
                if (map != null) {
                    val viewport = sourceViewport.takeIf { sourceMapKey == map.key }
                    RouteOriginCanvas(map, database, darken, viewport) { point, scaledWidth ->
                        if (map.destinationFloor != null && point.y !in map.destinationFloor) {
                            showDifferentFloor = true
                        } else {
                            if (viewport != null && sourceWidth > 0f) {
                                selections.setMapZoomLevel((scaledWidth / sourceWidth).coerceIn(0.25f, 3f))
                            }
                            onSelect(point)
                        }
                    }
                } else {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        if (isLoading) {
                            CircularProgressIndicator()
                        } else {
                            Text(stringResource(R.string.route_go_here_map_unavailable))
                        }
                    }
                }
            }
        }
        if (showDifferentFloor) {
            AlertDialog(
                onDismissRequest = { showDifferentFloor = false },
                text = { Text(stringResource(R.string.route_go_here_different_floor)) },
                confirmButton = {
                    TextButton(onClick = { showDifferentFloor = false }) { Text(stringResource(R.string.ok)) }
                }
            )
        }
    }
}
