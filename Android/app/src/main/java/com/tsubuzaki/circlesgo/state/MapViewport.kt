package com.tsubuzaki.circlesgo.state

import androidx.compose.ui.geometry.Offset

data class MapViewport(val center: Offset, val scaledWidth: Float) {
    fun offset(viewCenter: Offset, width: Float, height: Float) =
        viewCenter - Offset(center.x * width, center.y * height)

    companion object {
        fun capture(viewCenter: Offset, offset: Offset, width: Float, height: Float, density: Float): MapViewport {
            val focus = viewCenter - offset
            return MapViewport(Offset(focus.x / width, focus.y / height), width / density)
        }
    }
}
