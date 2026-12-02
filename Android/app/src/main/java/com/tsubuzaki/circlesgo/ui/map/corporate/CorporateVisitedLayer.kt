package com.tsubuzaki.circlesgo.ui.map.corporate

import android.graphics.RectF
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.Dp
import com.tsubuzaki.circlesgo.database.tables.CorporateLayout
import kotlin.math.min

@Composable
fun CorporateVisitedLayer(
    layouts: List<CorporateLayout>,
    visitedBoothIDs: Set<Int>,
    favoriteBoothIDs: Set<Int>,
    darkenInDarkMode: Boolean,
    canvasWidth: Dp,
    canvasHeight: Dp
) {
    val isInverted = darkenInDarkMode && isSystemInDarkTheme()
    val rects = mutableMapOf<Int, RectF>()
    for (layout in layouts) {
        if (layout.boothID !in visitedBoothIDs) continue
        val rect = layout.rect
        rects[layout.boothID] = rects[layout.boothID]?.apply { union(rect) } ?: rect
    }
    if (rects.isEmpty()) return

    Canvas(modifier = Modifier.size(canvasWidth, canvasHeight)) {
        for ((boothID, rect) in rects) {
            val path = checkmarkPath(rect, density)
            if (boothID in favoriteBoothIDs) {
                drawPath(path, Color.Black.copy(alpha = 0.5f), style = stroke(5f * density))
                drawPath(path, Color.White, style = stroke(3f * density))
            } else {
                drawPath(path, if (isInverted) Color.Black else Color.White, style = stroke(5f * density))
                drawPath(path, if (isInverted) Color.White else Color.Black, style = stroke(3f * density))
            }
        }
    }
}

private fun stroke(width: Float) = Stroke(width = width, cap = StrokeCap.Round, join = StrokeJoin.Round)

private fun checkmarkPath(rect: RectF, density: Float): Path {
    val side = min(min(rect.width(), rect.height()), 48f)
    val left = rect.left + (rect.width() - side) / 2f
    val top = rect.top + (rect.height() - side) / 2f
    return Path().apply {
        moveTo((left + side * 0.20f) * density, (top + side * 0.50f) * density)
        lineTo((left + side * 0.45f) * density, (top + side * 0.80f) * density)
        lineTo((left + side * 0.80f) * density, (top + side * 0.20f) * density)
    }
}
