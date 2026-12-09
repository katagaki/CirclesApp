package com.tsubuzaki.circlesgo.ui.map

import android.graphics.PointF
import android.graphics.RectF
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.tween
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.database.tables.LayoutCatalogMapping
import com.tsubuzaki.circlesgo.database.types.LayoutType
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.PopoverData
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

private const val MIN_MAP_ZOOM = 0.25f
private const val MAX_MAP_ZOOM = 3.0f
private val MAP_EDGE_MARGIN = 96.dp

@Composable
fun MapGestureLayer(
    layouts: Map<LayoutCatalogMapping, List<Int>>,
    spaceSize: Int,
    canvasWidth: Dp,
    canvasHeight: Dp,
    popoverData: PopoverData?,
    mapper: Mapper,
    zoomScale: Float,
    onZoomChange: (Float) -> Unit,
    scrollToPosition: PointF?,
    onScrollCompleted: () -> Unit,
    topInset: Dp = 0.dp,
    onLongPress: (Float, Float) -> Unit = { _, _ -> },
    onTapIntercept: (Float, Float) -> Boolean = { _, _ -> false },
    popoverContent: @Composable (Offset, Float, DpSize) -> Unit = { _, _, _ -> },
    content: @Composable () -> Unit
) {
    var currentZoom by remember { mutableFloatStateOf(zoomScale) }
    val currentOnLongPress by rememberUpdatedState(onLongPress)
    val currentOnTapIntercept by rememberUpdatedState(onTapIntercept)
    val currentOnZoomChange by rememberUpdatedState(onZoomChange)
    val currentPopoverData by rememberUpdatedState(popoverData)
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

    LaunchedEffect(canvasWidth, canvasHeight, viewportSize) {
        if (viewportSize != IntSize.Zero && canvasWidth.value > 0 && canvasHeight.value > 0) {
            offset = getCoercedOffset(offset)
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

    Box(
        modifier = Modifier
            .fillMaxSize()
            .onSizeChanged { viewportSize = it }
            .pointerInput(Unit) {
                detectTransformGestures { centroid, pan, zoom, _ ->
                    zoomJob?.cancel()
                    val oldZoom = currentZoom
                    val newZoom = (currentZoom * zoom).coerceIn(MIN_MAP_ZOOM, MAX_MAP_ZOOM)
                    currentOnZoomChange(newZoom)
                    currentZoom = newZoom

                    val gestureZoom = newZoom / oldZoom
                    val newOffset =
                        offset * gestureZoom + centroid * (1 - gestureZoom) + pan

                    offset = getCoercedOffset(newOffset)
                }
            }
            .pointerInput(layouts, density, currentZoom, offset) {
                detectTapGestures(onLongPress = { pressOffset ->
                    val mapX = (pressOffset.x - offset.x) / currentZoom / density.density
                    val mapY = (pressOffset.y - offset.y) / currentZoom / density.density
                    currentOnLongPress(mapX, mapY)
                }, onDoubleTap = { tapOffset ->
                    zoomAt(tapOffset)
                }) { tapOffset ->
                    val mapX = (tapOffset.x - offset.x) / currentZoom
                    val mapY = (tapOffset.y - offset.y) / currentZoom

                    val mapXDp = mapX / density.density
                    val mapYDp = mapY / density.density

                    if (currentOnTapIntercept(mapXDp, mapYDp)) return@detectTapGestures

                    val x = mapXDp.toInt()
                    val y = mapYDp.toInt()

                    for ((layout, webCatalogIDs) in layouts) {
                        val xMin = layout.positionX
                        val xMax = layout.positionX + spaceSize
                        val yMin = layout.positionY
                        val yMax = layout.positionY + spaceSize

                        if (x in xMin until xMax && y in yMin until yMax) {
                            val newPopover = PopoverData(
                                layout = layout,
                                webCatalogIDs = webCatalogIDs,
                                reversed = layout.layoutType == LayoutType.A_ON_BOTTOM ||
                                        layout.layoutType == LayoutType.A_ON_RIGHT,
                                sourceRect = RectF(
                                    xMin.toFloat(), yMin.toFloat(),
                                    xMax.toFloat(), yMax.toFloat()
                                )
                            )
                            if (currentPopoverData?.id == newPopover.id) {
                                mapper.setPopoverData(null)
                            } else {
                                mapper.setPopoverData(newPopover)
                            }
                            return@detectTapGestures
                        }
                    }
                    mapper.setPopoverData(null)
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
