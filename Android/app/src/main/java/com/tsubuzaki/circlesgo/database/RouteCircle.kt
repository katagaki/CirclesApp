package com.tsubuzaki.circlesgo.database

import com.tsubuzaki.circlesgo.database.tables.combinedSpaceNumber

data class RouteCircle(
    val circleID: Int,
    val webCatalogID: Int,
    val name: String,
    val blockName: String,
    val spaceNumber: Int,
    val spaceNumberSuffix: Int
) {
    val spaceName: String
        get() = "$blockName${combinedSpaceNumber(spaceNumber, spaceNumberSuffix)}"
}
