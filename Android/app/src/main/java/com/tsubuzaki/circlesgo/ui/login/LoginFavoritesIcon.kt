package com.tsubuzaki.circlesgo.ui.login

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.ui.navi.IconDrawing
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

@Composable
fun LoginFavoritesIcon() {
    val drawing = IconDrawing(isSystemInDarkTheme())
    Canvas(Modifier.size(36.dp)) {
        with(drawing) {
            val side = size.width
            val star = Path().apply {
                moveTo(center.x, side * 0.04f)
                for (i in 1..9) {
                    val angle = i * PI / 5
                    val radius = side * if (i % 2 == 0) 0.48f else 0.25f
                    lineTo(center.x + radius * sin(angle).toFloat(), side * 0.52f - radius * cos(angle).toFloat())
                }
                close()
            }
            fillOutlined(star, Rect(center, side / 2), pink, deepPink, side * 0.05f)
        }
    }
}
