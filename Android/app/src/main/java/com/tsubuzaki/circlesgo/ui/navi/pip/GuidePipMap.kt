package com.tsubuzaki.circlesgo.ui.navi.pip

import android.graphics.Bitmap
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.ui.map.MapImageLayer
import com.tsubuzaki.circlesgo.ui.map.MapRouteLayer
import com.tsubuzaki.circlesgo.wayfinding.RoutePoint
import kotlin.math.min

private const val MIN_ZOOM = 0.18f
private const val MAX_ZOOM = 0.7f

@Composable
fun GuidePipMap(navigator: Navigator, darkenInDarkMode: Boolean, modifier: Modifier = Modifier) {
    val hasRoute = navigator.route != null
    val image by produceState<Bitmap?>(null, hasRoute) {
        if (hasRoute) value = navigator.activeMapImage()
    }
    val bitmap = image ?: return Box(modifier)
    BoxWithConstraints(modifier = modifier.clipToBounds()) {
        val width = maxWidth.value
        val height = maxHeight.value
        val (center, zoom) = camera(navigator, width, height)
        Box(
            modifier = Modifier
                .wrapContentSize(Alignment.TopStart, unbounded = true)
                .graphicsLayer {
                    transformOrigin = TransformOrigin(0f, 0f)
                    scaleX = zoom
                    scaleY = zoom
                    translationX = (width / 2f - center.x.toFloat() * zoom).dp.toPx()
                    translationY = (height / 2f - center.y.toFloat() * zoom).dp.toPx()
                }
                .requiredSize(bitmap.width.dp, bitmap.height.dp)
        ) {
            MapImageLayer(bitmap, bitmap.width.dp, bitmap.height.dp, darkenInDarkMode)
            MapRouteLayer(navigator, Navigator.PLANNING_SPACE_SIZE.toInt(), bitmap.width.dp, bitmap.height.dp)
        }
    }
}

/** Frames the whole step, or where the visitor stands when the step is too long to fit. */
private fun camera(navigator: Navigator, width: Float, height: Float): Pair<RoutePoint, Float> {
    val location = navigator.currentLocation ?: RoutePoint(0.0, 0.0)
    val path = navigator.currentStep?.path.orEmpty()
    if (navigator.isFinished || path.isEmpty()) return location to MAX_ZOOM
    val minX = path.minOf { it.x }
    val maxX = path.maxOf { it.x }
    val minY = path.minOf { it.y }
    val maxY = path.maxOf { it.y }
    val margin = Navigator.PLANNING_SPACE_SIZE * 3.0
    val fitting = min(width / (maxX - minX + margin), height / (maxY - minY + margin)).toFloat()
    if (fitting < MIN_ZOOM) return location to MIN_ZOOM
    return RoutePoint((minX + maxX) / 2.0, (minY + maxY) / 2.0) to min(fitting, MAX_ZOOM)
}
