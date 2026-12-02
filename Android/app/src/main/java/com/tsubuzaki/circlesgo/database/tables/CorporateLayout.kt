package com.tsubuzaki.circlesgo.database.tables

import android.database.Cursor
import android.graphics.RectF
import kotlin.math.abs
import kotlin.math.min

data class CorporateLayout(
    val boothID: Int,
    val sequence: Int,
    val area: String,
    val left: Float,
    val top: Float,
    val width: Float,
    val height: Float,
    val isCut: Boolean
) {
    val id: String get() = "$boothID-$area-$sequence"

    val rect: RectF get() = RectF(left, top, left + width, top + height)

    companion object {
        const val TABLE_NAME = "ComiketBoothLayout"

        fun fromCursor(cursor: Cursor): CorporateLayout {
            val x1 = cursor.getInt(cursor.getColumnIndexOrThrow("x1"))
            val y1 = cursor.getInt(cursor.getColumnIndexOrThrow("y1"))
            val x2 = cursor.getInt(cursor.getColumnIndexOrThrow("x2"))
            val y2 = cursor.getInt(cursor.getColumnIndexOrThrow("y2"))
            return CorporateLayout(
                boothID = cursor.getInt(cursor.getColumnIndexOrThrow("boothId")),
                sequence = cursor.getInt(cursor.getColumnIndexOrThrow("seq")),
                area = cursor.getString(cursor.getColumnIndexOrThrow("area")) ?: "",
                left = min(x1, x2).toFloat(),
                top = min(y1, y2).toFloat(),
                width = abs(x2 - x1).toFloat(),
                height = abs(y2 - y1).toFloat(),
                isCut = cursor.getInt(cursor.getColumnIndexOrThrow("isCut")) == 1
            )
        }
    }
}
