package com.tsubuzaki.circlesgo.ui.login

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.ui.navi.IconDrawing

@Composable
fun LoginCatalogIcon() {
    val drawing = IconDrawing(isSystemInDarkTheme())
    Canvas(Modifier.size(36.dp)) {
        with(drawing) {
            val side = size.width
            val tiles = listOf(red to deepRed, green to deepGreen, purple to deepPurple, teal to deepTeal)
            tiles.forEachIndexed { index, (top, bottom) ->
                val x = (0.04f + index % 2 * 0.5f) * side
                val y = (0.04f + index / 2 * 0.5f) * side
                val rect = Rect(x, y, x + side * 0.42f, y + side * 0.42f)
                val tile = Path().apply { addRoundRect(RoundRect(rect, CornerRadius(side * 0.08f))) }
                fillOutlined(tile, rect, top, bottom, side * 0.045f)
            }
        }
    }
}
