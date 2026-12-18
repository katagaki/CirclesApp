package com.tsubuzaki.circlesgo.ui.login

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.ui.navi.IconDrawing
import kotlin.math.ceil

@Composable
fun LoginHero() {
    val background = MaterialTheme.colorScheme.surfaceContainer
    val dark = isSystemInDarkTheme()
    Box(
        modifier = Modifier.fillMaxWidth().background(background).statusBarsPadding()
            .heightIn(min = 156.dp).clipToBounds().drawWithCache {
                val palette = IconDrawing(dark)
                val highlights = with(palette) {
                    listOf(
                        pink to listOf(4, 13), orange to listOf(5, 7, 8, 9),
                        orange to listOf(6, 10), purple to listOf(11),
                        green to listOf(3, 12), blue to emptyList(),
                        blue to listOf(9, 10, 11), cyan to listOf(13),
                        pink to listOf(14, 15), green to listOf(7)
                    )
                }
                val label = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    textSize = 14f
                    textAlign = Paint.Align.CENTER
                    typeface = Typeface.DEFAULT_BOLD
                    color = palette.green.copy(alpha = 0.5f).toArgb()
                }
                val fade = Brush.verticalGradient(
                    listOf(background.copy(alpha = 0f), background.copy(alpha = 0f),
                        background.copy(alpha = 0.8f), background.copy(alpha = 0.92f))
                )
                val unit = density
                val columns = ceil((size.width + size.height) / density / 88).toInt()
                val rows = ceil((size.height + size.width * 0.23f) / density / 204).toInt()
                onDrawBehind {
                    withTransform({
                        translate(center.x, center.y)
                        rotate(-13f, Offset.Zero)
                        scale(unit, unit, Offset.Zero)
                    }) {
                        for (column in -columns..columns) {
                            for (row in -rows..rows) {
                                val index = Math.floorMod(column + row * 3 + 7, highlights.size)
                                translate(column * 44f, row * 102f) {
                                    drawIsland(column, highlights[index], palette.outline, label)
                                }
                            }
                        }
                    }
                    drawRect(fade)
                }
            },
        contentAlignment = Alignment.BottomCenter
    ) {
        Text(
            text = stringResource(R.string.login_title),
            style = MaterialTheme.typography.headlineMedium,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.widthIn(max = 540.dp).fillMaxWidth()
                .padding(horizontal = 24.dp, vertical = 16.dp).semantics { heading() }
        )
    }
}

private fun DrawScope.drawIsland(column: Int, highlight: Pair<Color, List<Int>>, ink: Color, label: Paint) {
    val letter = 'A' + Math.floorMod(13 - column, 26)
    drawContext.canvas.nativeCanvas.drawText(letter.toString(), 0f, -(label.ascent() + label.descent()) / 2, label)
    val origin = Offset(-10f, 11f)
    val island = Size(20f, 80f)
    drawRoundRect(ink.copy(alpha = 0.035f), origin, island, CornerRadius(2f))
    val (color, booths) = highlight
    for (booth in booths) {
        val position = Offset(if (booth % 2 == 0) -10f else 0f, 11f + booth / 2 * 10f)
        drawRect(color.copy(alpha = 0.55f), position, Size(10f, 10f))
    }
    val grid = ink.copy(alpha = 0.24f)
    drawRoundRect(grid, origin, island, CornerRadius(2f), style = Stroke(0.85f))
    drawLine(grid, Offset(0f, 11f), Offset(0f, 91f), 0.85f)
    for (line in 1..7) {
        val y = 11f + line * 10
        drawLine(grid, Offset(-10f, y), Offset(10f, y), 0.85f)
    }
}
