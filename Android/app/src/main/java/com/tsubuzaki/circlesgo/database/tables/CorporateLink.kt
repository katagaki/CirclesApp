package com.tsubuzaki.circlesgo.database.tables

import android.database.Cursor

data class CorporateLink(
    val boothID: Int,
    val displayOrder: Int,
    val linkURL: String?,
    val imageURL: String?
) {
    companion object {
        const val TABLE_NAME = "ComiketBoothLink"

        fun fromCursor(cursor: Cursor): CorporateLink {
            val linkIndex = cursor.getColumnIndexOrThrow("linkUrl")
            val imageIndex = cursor.getColumnIndexOrThrow("imageUrl")
            return CorporateLink(
                boothID = cursor.getInt(cursor.getColumnIndexOrThrow("boothId")),
                displayOrder = cursor.getInt(cursor.getColumnIndexOrThrow("displayOrder")),
                linkURL = if (cursor.isNull(linkIndex)) null else cursor.getString(linkIndex),
                imageURL = if (cursor.isNull(imageIndex)) null else cursor.getString(imageIndex)
            )
        }
    }
}
