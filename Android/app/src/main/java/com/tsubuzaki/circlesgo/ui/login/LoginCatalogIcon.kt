package com.tsubuzaki.circlesgo.ui.login

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.ui.navi.IconDrawing

@Composable
fun LoginCatalogIcon() {
    val drawing = IconDrawing(isSystemInDarkTheme())
    Canvas(Modifier.size(36.dp)) {
        with(drawing) {
            val side = size.width
            val tiles = listOf(
                red to deepRed, orange to deepOrange, yellow to deepYellow,
                green to deepGreen, cyan to deepCyan, blue to deepBlue,
                purple to deepPurple, pink to deepPink, gray to deepGray
            )
            tiles.forEachIndexed { index, (top, bottom) ->
                val x = (0.04f + index % 3 * 0.33f) * side
                val y = (0.04f + index / 3 * 0.33f) * side
                val rect = Rect(x, y, x + side * 0.26f, y + side * 0.26f)
                fillOutlined(roundedRect(rect), rect, top, bottom, side * 0.035f)
            }
        }
    }
}
