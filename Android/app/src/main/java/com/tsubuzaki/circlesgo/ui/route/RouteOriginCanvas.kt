package com.tsubuzaki.circlesgo.ui.route

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.ui.map.MapGestureLayer
import com.tsubuzaki.circlesgo.ui.map.MapImageLayer
import com.tsubuzaki.circlesgo.ui.map.corporate.CorporateCutLayer
import com.tsubuzaki.circlesgo.wayfinding.RoutePoint

@Composable
internal fun RouteOriginCanvas(
    map: RouteOriginMap,
    database: CatalogDatabase,
    darken: Boolean,
    onSelect: (RoutePoint) -> Unit
) {
    BoxWithConstraints(
        Modifier.fillMaxSize().clipToBounds()
            .background(if (isSystemInDarkTheme() && darken) Color.Black else Color.White)
    ) {
        val width = map.image.width.dp
        val height = map.image.height.dp
        val fit = minOf(1f, maxWidth / width, maxHeight / height)
        if (fit <= 0f) return@BoxWithConstraints
        var zoom by remember(fit) { mutableFloatStateOf(fit) }
        MapGestureLayer(
            canvasWidth = width,
            canvasHeight = height,
            zoomScale = zoom,
            onZoomChange = { zoom = it },
            minimumZoom = fit,
            onTap = { x, y ->
                if (x >= 0 && y >= 0 && x < width.value && y < height.value) {
                    onSelect(RoutePoint(x.toDouble(), y.toDouble()))
                }
            }
        ) {
            MapImageLayer(map.image, width, height, darken)
            if (map.layouts.isNotEmpty()) {
                CorporateCutLayer(map.layouts, database.corporate, width, height)
            }
        }
    }
}
