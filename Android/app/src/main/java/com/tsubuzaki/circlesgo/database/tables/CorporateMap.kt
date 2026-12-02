package com.tsubuzaki.circlesgo.database.tables

import android.database.Cursor

data class CorporateMap(
    val eventNumber: Int,
    val area: String,
    val scale: Int,
    val width: Int,
    val height: Int
) {
    companion object {
        const val TABLE_NAME = "ComiketBoothMap"

        fun fromCursor(cursor: Cursor): CorporateMap {
            return CorporateMap(
                eventNumber = cursor.getInt(cursor.getColumnIndexOrThrow("comiketNo")),
                area = cursor.getString(cursor.getColumnIndexOrThrow("area")) ?: "",
                scale = cursor.getInt(cursor.getColumnIndexOrThrow("scale")),
                width = cursor.getInt(cursor.getColumnIndexOrThrow("width")),
                height = cursor.getInt(cursor.getColumnIndexOrThrow("height"))
            )
        }
    }
}
