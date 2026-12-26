package com.tsubuzaki.circlesgo.database.tables

import android.graphics.RectF
import com.tsubuzaki.circlesgo.database.types.LayoutType

data class LayoutCatalogMapping(
    val blockID: Int,
    val spaceNumber: Int,
    val positionX: Int,
    val positionY: Int,
    val layoutType: LayoutType,
    /** Set on custom maps, whose areas each have their own size. */
    val width: Int? = null,
    val height: Int? = null
) {
    fun viewID(): String = "$blockID,$spaceNumber"

    fun rect(spaceSize: Int): RectF = RectF(
        positionX.toFloat(),
        positionY.toFloat(),
        (positionX + (width ?: spaceSize)).toFloat(),
        (positionY + (height ?: spaceSize)).toFloat()
    )

    /** The part of the space one of its circles takes up, counted from the left or the top. */
    fun rect(spaceSize: Int, index: Int, total: Int): RectF {
        val rect = rect(spaceSize)
        when (layoutType) {
            LayoutType.A_ON_LEFT, LayoutType.A_ON_RIGHT, LayoutType.UNKNOWN -> {
                val width = rect.width() / total
                rect.left += index * width
                rect.right = rect.left + width
            }

            LayoutType.A_ON_TOP, LayoutType.A_ON_BOTTOM -> {
                val height = rect.height() / total
                rect.top += index * height
                rect.bottom = rect.top + height
            }
        }
        return rect
    }
}
