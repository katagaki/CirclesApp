package com.tsubuzaki.circlesgo.customevents

import kotlin.math.max
import kotlin.math.roundToInt

/** Sizes a map image for storage, and moves everything placed on it by the same amount. */
object CustomMapGeometry {

    const val MAX_SIDE = 3600

    fun outputSize(width: Int, height: Int, maxSide: Int = MAX_SIDE): Pair<Int, Int> {
        val longest = max(width, height)
        if (longest <= maxSide) return width to height
        val scale = maxSide.toDouble() / longest
        return max(1, (width * scale).roundToInt()) to max(1, (height * scale).roundToInt())
    }

    /** Fits a map to the image actually stored for it. */
    fun fitted(map: CustomMap, width: Int, height: Int): CustomMap {
        val scaleX = width.toDouble() / map.imageWidth
        val scaleY = height.toDouble() / map.imageHeight
        return map.copy(
            imageWidth = width,
            imageHeight = height,
            spaceSize = max(1, (map.spaceSize * scaleX).roundToInt()),
            spaces = map.spaces.map { fitted(it, scaleX, scaleY, width, height) }
        )
    }

    private fun fitted(
        space: CustomMapSpace,
        scaleX: Double,
        scaleY: Double,
        width: Int,
        height: Int
    ): CustomMapSpace {
        val x = (space.x * scaleX).roundToInt().coerceIn(0, width - 1)
        val y = (space.y * scaleY).roundToInt().coerceIn(0, height - 1)
        return space.copy(
            x = x,
            y = y,
            width = space.width?.let { (it * scaleX).roundToInt().coerceIn(1, width - x) },
            height = space.height?.let { (it * scaleY).roundToInt().coerceIn(1, height - y) }
        )
    }
}
