package com.tsubuzaki.circlesgo.state

import androidx.compose.ui.geometry.Offset
import org.junit.Assert.assertEquals
import org.junit.Test

class MapViewportTest {
    @Test
    fun openingATallerPickerPreservesTheVisibleCenterAtHigherResolution() {
        val source = MapViewport.capture(
            viewCenter = Offset(400f, 400f),
            offset = Offset(-600f, -1100f),
            width = 2400f,
            height = 3600f,
            density = 2f
        )
        val pickerZoom = source.scaledWidth / 1600f
        assertEquals(0.75f, pickerZoom, 0f)
        val position = source.offset(Offset(400f, 800f), 1600f * pickerZoom * 2f, 2400f * pickerZoom * 2f)
        assertEquals(Offset(-600f, -700f), position)
    }

    @Test
    fun positionSurvivesAChangeInDisplayDensity() {
        val source = MapViewport.capture(Offset(540f, 863f), Offset(-405f, -901f), 2700f, 4200f, 3f)
        val position = source.offset(Offset(360f, 600f), 1800f, 2800f)
        assertEquals(Offset(-270f, -576f), position)
        assertEquals(900f, source.scaledWidth, 0f)
    }
}
