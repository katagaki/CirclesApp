package com.tsubuzaki.circlesgo.database.tables

import android.database.Cursor

data class CorporateBooth(
    val eventNumber: Int,
    val id: Int,
    val name: String,
    val boothNumber: Int,
    val summary: String,
    val products: String,
    val area: String?
) {
    companion object {
        const val TABLE_NAME = "ComiketBooth"

        fun fromCursor(cursor: Cursor): CorporateBooth {
            val areaIndex = cursor.getColumnIndexOrThrow("area")
            return CorporateBooth(
                eventNumber = cursor.getInt(cursor.getColumnIndexOrThrow("comiketNo")),
                id = cursor.getInt(cursor.getColumnIndexOrThrow("boothId")),
                name = cursor.getString(cursor.getColumnIndexOrThrow("name")) ?: "",
                boothNumber = cursor.getInt(cursor.getColumnIndexOrThrow("boothNo")),
                summary = cursor.getString(cursor.getColumnIndexOrThrow("description")) ?: "",
                products = cursor.getString(cursor.getColumnIndexOrThrow("product")) ?: "",
                area = if (cursor.isNull(areaIndex)) null else cursor.getString(areaIndex)
            )
        }
    }
}
