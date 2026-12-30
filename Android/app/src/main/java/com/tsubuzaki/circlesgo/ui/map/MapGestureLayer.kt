package com.tsubuzaki.circlesgo.ui.map

import android.graphics.PointF
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.tween
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.state.MapViewport
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

private const val MIN_MAP_ZOOM = 0.25f
private const val MAX_MAP_ZOOM = 3.0f
private val MAP_EDGE_MARGIN = 24.dp

@Composable
fun MapGestureLayer(
    canvasWidth: Dp,
    canvasHeight: Dp,
    zoomScale: Float,
    onZoomChange: (Float) -> Unit,
    onTap: (Float, Float) -> Unit,
    onViewportChange: (MapViewport) -> Unit,
    initialViewport: MapViewport? = null,
    scrollToPosition: PointF? = null,
    onScrollCompleted: () -> Unit = {},
    topInset: Dp = 0.dp,
    minimumZoom: Float = MIN_MAP_ZOOM,
    onLongPress: (Float, Float) -> Unit = { _, _ -> },
    popoverContent: @Composable (Offset, Float, DpSize) -> Unit = { _, _, _ -> },
    content: @Composable () -> Unit
) {
    var currentZoom by remember { mutableFloatStateOf(zoomScale) }
    val currentMinimumZoom by rememberUpdatedState(minimumZoom)
    val currentOnLongPress by rememberUpdatedState(onLongPress)
    val currentOnTap by rememberUpdatedState(onTap)
    val currentOnZoomChange by rememberUpdatedState(onZoomChange)
    val currentCanvasWidth by rememberUpdatedState(canvasWidth)
    val currentCanvasHeight by rememberUpdatedState(canvasHeight)
    var offset by remember { mutableStateOf(Offset.Zero) }
    var viewportSize by remember { mutableStateOf(IntSize.Zero) }

    LaunchedEffect(zoomScale) {
        currentZoom = zoomScale
    }

    val density = LocalDensity.current
    val currentDensity by rememberUpdatedState(density)
    val topInsetPx = with(density) { topInset.toPx() }
    val currentTopInsetPx by rememberUpdatedState(topInsetPx)
    fun viewCenter(size: IntSize) = Offset(size.width / 2f, (size.height + topInsetPx) / 2f)
    val scaledWidth = with(density) { (canvasWidth * currentZoom).toPx() }
    val scaledHeight = with(density) { (canvasHeight * currentZoom).toPx() }
    fun coerceAxis(proposed: Float, viewport: Float, zoomed: Float, start: Float, margin: Float): Float {
        val min = viewport - zoomed - margin
        val max = start + margin
        return if (min > max) (min + max) / 2f else proposed.coerceIn(min, max)
    }

    fun getCoercedOffset(proposedOffset: Offset): Offset {
        val zoomedWidth = with(currentDensity) { (currentCanvasWidth * currentZoom).toPx() }
        val zoomedHeight = with(currentDensity) { (currentCanvasHeight * currentZoom).toPx() }
        val margin = with(currentDensity) { MAP_EDGE_MARGIN.toPx() }

        return Offset(
            coerceAxis(proposedOffset.x, viewportSize.width.toFloat(), zoomedWidth, 0f, margin),
            coerceAxis(proposedOffset.y, viewportSize.height.toFloat(), zoomedHeight, currentTopInsetPx, margin)
        )
    }

    // Move the map with the top inset so what was visible stays put when the
    // inset is first measured or changes
    var appliedTopInsetPx by remember { mutableFloatStateOf(0f) }
    LaunchedEffect(topInsetPx) {
        offset = getCoercedOffset(offset.copy(y = offset.y + topInsetPx - appliedTopInsetPx))
        appliedTopInsetPx = topInsetPx
    }

    LaunchedEffect(canvasWidth, canvasHeight) {
        if (viewportSize != IntSize.Zero && scaledWidth > 0 && scaledHeight > 0) {
            offset = getCoercedOffset(offset)
        }
    }
    SideEffect {
        if (viewportSize != IntSize.Zero && scaledWidth > 0 && scaledHeight > 0) {
            onViewportChange(MapViewport.capture(viewCenter(viewportSize), offset, scaledWidth, scaledHeight, density.density))
        }
    }

    val scope = rememberCoroutineScope()
    var zoomJob by remember { mutableStateOf<Job?>(null) }
    fun zoomAt(tapOffset: Offset) {
        val startZoom = currentZoom
        val startOffset = offset
        val targetZoom = if (startZoom >= MAX_MAP_ZOOM - 0.01f) 1.0f else (startZoom * 2).coerceAtMost(MAX_MAP_ZOOM)
        val mapPoint = (tapOffset - startOffset) / startZoom
        val targetOffset = Offset(viewportSize.width / 2f, viewportSize.height / 2f) - mapPoint * targetZoom
        zoomJob?.cancel()
        zoomJob = scope.launch {
            animate(0f, 1f, animationSpec = tween(300)) { progress, _ ->
                currentZoom = startZoom + (targetZoom - startZoom) * progress
                offset = getCoercedOffset(lerp(startOffset, targetOffset, progress))
            }
            currentOnZoomChange(targetZoom)
        }
    }

    LaunchedEffect(scrollToPosition, currentZoom, viewportSize, canvasWidth, canvasHeight, topInset) {
        scrollToPosition?.let {
            if (viewportSize != IntSize.Zero && canvasWidth.value > 0 && canvasHeight.value > 0) {
                // The target position is in map (dp) units while the viewport
                // is in pixels, so convert before offsetting. Bias the target
                // above the centre of the area below the top inset as well: the
                // bottom sheet covers the lower part of the map and a centred
                // target lands behind it
                val targetX = with(density) { it.x.dp.toPx() } * currentZoom
                val targetY = with(density) { it.y.dp.toPx() } * currentZoom
                val newOffset = Offset(
                    x = (viewportSize.width / 2) - targetX,
                    y = topInsetPx + (viewportSize.height - topInsetPx) * 0.32f - targetY
                )
                offset = getCoercedOffset(newOffset)
                onScrollCompleted()
            }
        }
    }

    var canTap by remember { mutableStateOf(false) }
    Box(
        modifier = Modifier
            .fillMaxSize()
            .onSizeChanged { size ->
                val firstLayout = viewportSize == IntSize.Zero
                viewportSize = size
                val start = if (firstLayout && initialViewport != null) {
                    initialViewport.offset(viewCenter(size), scaledWidth, scaledHeight)
                } else {
                    offset
                }
                offset = getCoercedOffset(start)
            }
            .pointerInput(Unit) {
                awaitEachGesture {
                    val start = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                    canTap = zoomJob?.isActive != true
                    do {
                        val event = awaitPointerEvent(PointerEventPass.Initial)
                        val touch = event.changes.singleOrNull()
                        if (touch == null || touch.id != start.id ||
                            (touch.position - start.position).getDistance() > viewConfiguration.touchSlop
                        ) {
                            canTap = false
                        }
                    } while (event.changes.any { it.pressed })
                }
            }
            .pointerInput(Unit) {
                detectTransformGestures { centroid, pan, zoom, _ ->
                    zoomJob?.cancel()
                    val oldZoom = currentZoom
                    val newZoom = (currentZoom * zoom).coerceIn(currentMinimumZoom, MAX_MAP_ZOOM)
                    currentOnZoomChange(newZoom)
                    currentZoom = newZoom

                    val gestureZoom = newZoom / oldZoom
                    val newOffset =
                        offset * gestureZoom + centroid * (1 - gestureZoom) + pan

                    offset = getCoercedOffset(newOffset)
                }
            }
            .pointerInput(canvasWidth, canvasHeight, density, currentZoom, offset) {
                detectTapGestures(onLongPress = { pressOffset ->
                    if (!canTap) return@detectTapGestures
                    val mapX = (pressOffset.x - offset.x) / currentZoom / density.density
                    val mapY = (pressOffset.y - offset.y) / currentZoom / density.density
                    currentOnLongPress(mapX, mapY)
                }, onDoubleTap = { tapOffset ->
                    if (canTap) zoomAt(tapOffset)
                }) { tapOffset ->
                    if (!canTap) return@detectTapGestures
                    val point = (tapOffset - offset) / currentZoom / density.density
                    currentOnTap(point.x, point.y)
                }
            }
    ) {
        Box(
            modifier = Modifier
                .graphicsLayer(
                    scaleX = currentZoom,
                    scaleY = currentZoom,
                    translationX = offset.x,
                    translationY = offset.y,
                    transformOrigin = TransformOrigin(0f, 0f)
                )
        ) {
            content()
        }
    }

    val viewportDpSize = with(density) {
        DpSize(viewportSize.width.toDp(), viewportSize.height.toDp())
    }
    popoverContent(offset, currentZoom, viewportDpSize)
}
