package com.tsubuzaki.circlesgo.ui.customevents

import android.graphics.Bitmap
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import com.tsubuzaki.circlesgo.customevents.MapArea
import com.tsubuzaki.circlesgo.customevents.MapRect
import kotlin.math.abs
import kotlin.math.min
import kotlin.math.roundToInt

enum class MapEditorMode {
    SELECT,
    ADD
}

@Composable
fun MapEditorCanvas(
    bitmap: Bitmap,
    areas: List<MapArea>,
    selectedAreaId: String?,
    mode: MapEditorMode,
    onSelectArea: (String?) -> Unit,
    onAddArea: (MapRect) -> Unit,
    modifier: Modifier = Modifier
) {
    val imageBitmap = remember(bitmap) { bitmap.asImageBitmap() }
    val primaryColor = MaterialTheme.colorScheme.primary
    var viewSize by remember { mutableStateOf(IntSize.Zero) }
    var userScale by remember { mutableFloatStateOf(1f) }
    var userOffset by remember { mutableStateOf(Offset.Zero) }
    var dragStart by remember { mutableStateOf<Offset?>(null) }
    var dragEnd by remember { mutableStateOf<Offset?>(null) }

    val baseScale = if (viewSize.width > 0 && viewSize.height > 0 && bitmap.width > 0 && bitmap.height > 0) {
        min(
            viewSize.width.toFloat() / bitmap.width.toFloat(),
            viewSize.height.toFloat() / bitmap.height.toFloat()
        )
    } else {
        1f
    }
    val totalScale = baseScale * userScale
    val baseOffset = Offset(
        x = (viewSize.width - bitmap.width * totalScale) * 0.5f + userOffset.x,
        y = (viewSize.height - bitmap.height * totalScale) * 0.5f + userOffset.y
    )

    fun screenToMap(point: Offset): Offset = Offset(
        x = (point.x - baseOffset.x) / totalScale,
        y = (point.y - baseOffset.y) / totalScale
    )

    Box(
        modifier = modifier
            .fillMaxSize()
            .onSizeChanged { viewSize = it }
            .pointerInput(mode, areas, totalScale, baseOffset) {
                if (mode == MapEditorMode.SELECT) {
                    detectTapGestures { tap ->
                        val mapPt = screenToMap(tap)
                        val hit = areas.lastOrNull { it.rect.contains(mapPt.x, mapPt.y) }
                        onSelectArea(hit?.id)
                    }
                }
            }
            .pointerInput(mode, totalScale, baseOffset) {
                if (mode == MapEditorMode.SELECT) {
                    detectTransformGestures { _, pan, zoom, _ ->
                        userScale = (userScale * zoom).coerceIn(0.8f, 6f)
                        userOffset += pan
                    }
                } else {
                    detectDragGestures(
                        onDragStart = { start ->
                            val pt = screenToMap(start)
                            dragStart = pt
                            dragEnd = pt
                        },
                        onDrag = { change, _ ->
                            change.consume()
                            dragEnd = screenToMap(change.position)
                        },
                        onDragEnd = {
                            val s = dragStart
                            val e = dragEnd
                            if (s != null && e != null) {
                                val x = min(s.x, e.x).coerceIn(0f, bitmap.width.toFloat())
                                val y = min(s.y, e.y).coerceIn(0f, bitmap.height.toFloat())
                                val w = abs(e.x - s.x)
                                val h = abs(e.y - s.y)
                                if (w >= 12f && h >= 12f) {
                                    onAddArea(MapRect(x, y, w, h))
                                }
                            }
                            dragStart = null
                            dragEnd = null
                        },
                        onDragCancel = {
                            dragStart = null
                            dragEnd = null
                        }
                    )
                }
            }
    ) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            withTransform({
                translate(left = baseOffset.x, top = baseOffset.y)
                scale(scaleX = totalScale, scaleY = totalScale, pivot = Offset.Zero)
            }) {
                drawImage(
                    image = imageBitmap,
                    dstOffset = IntOffset.Zero,
                    dstSize = IntSize(bitmap.width, bitmap.height)
                )

                val strokeW = (2.5f / totalScale).coerceAtLeast(1f)
                for (area in areas) {
                    val isSelected = area.id == selectedAreaId
                    val color = when {
                        isSelected -> primaryColor
                        area.needsCheck -> Color(0xFFFF9800)
                        else -> Color(0xFF00897B)
                    }
                    val topLeft = Offset(area.rect.x, area.rect.y)
                    val rectSize = Size(area.rect.width, area.rect.height)
                    drawRect(
                        color = color.copy(alpha = if (isSelected) 0.35f else 0.18f),
                        topLeft = topLeft,
                        size = rectSize
                    )
                    drawRect(
                        color = color,
                        topLeft = topLeft,
                        size = rectSize,
                        style = Stroke(width = if (isSelected) strokeW * 1.6f else strokeW)
                    )
                }

                val s = dragStart
                val e = dragEnd
                if (s != null && e != null) {
                    val x = min(s.x, e.x)
                    val y = min(s.y, e.y)
                    val w = abs(e.x - s.x)
                    val h = abs(e.y - s.y)
                    drawRect(
                        color = primaryColor.copy(alpha = 0.25f),
                        topLeft = Offset(x, y),
                        size = Size(w, h)
                    )
                    drawRect(
                        color = primaryColor,
                        topLeft = Offset(x, y),
                        size = Size(w, h),
                        style = Stroke(width = strokeW * 1.5f)
                    )
                }
            }
        }
    }
}
