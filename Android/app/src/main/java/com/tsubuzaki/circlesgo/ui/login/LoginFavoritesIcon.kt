package com.tsubuzaki.circlesgo.ui.login

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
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
            val back = Rect(0.08f * side, 0.08f * side, 0.68f * side, 0.64f * side)
            rotate(-10f, back.center) {
                fillOutlined(roundedRect(back), back, green, deepGreen, side * 0.04f)
            }
            val front = Rect(0.3f * side, 0.3f * side, 0.94f * side, 0.94f * side)
            fillOutlined(roundedRect(front), front, red, deepRed, side * 0.04f)
            val origin = front.center + Offset(0f, 0.01f * side)
            val star = Path().apply {
                moveTo(origin.x, origin.y - 0.22f * side)
                for (i in 1..9) {
                    val angle = i * PI / 5
                    val radius = side * 0.22f * if (i % 2 == 0) 1f else 0.45f
                    lineTo(origin.x + radius * sin(angle).toFloat(), origin.y - radius * cos(angle).toFloat())
                }
                close()
            }
            drawPath(star, Color.White)
            drawPath(star, Color.White, style = Stroke(width = side * 0.025f, join = StrokeJoin.Round))
        }
    }
}
