package com.tsubuzaki.circlesgo.ui.login

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.ui.navi.IconDrawing

@Composable
fun LoginBuysIcon() {
    val drawing = IconDrawing(isSystemInDarkTheme())
    Canvas(Modifier.size(36.dp)) {
        with(drawing) {
            val side = size.width
            val back = Rect(0.38f * side, 0.1f * side, 0.88f * side, 0.86f * side)
            rotate(12f, back.center) { drawBag(back, green, deepGreen) }
            val front = Rect(0.11f * side, 0.12f * side, 0.65f * side, 0.96f * side)
            rotate(-8f, front.center) { drawBag(front, orange, deepOrange) }
        }
    }
}
