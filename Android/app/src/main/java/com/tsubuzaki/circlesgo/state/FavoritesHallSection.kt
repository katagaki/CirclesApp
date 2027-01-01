package com.tsubuzaki.circlesgo.state

import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.database.tables.ComiketMap

data class FavoritesHallSection(
    val id: Int,
    val name: String?,
    val entries: List<Entry>
) {
    data class Entry(val circle: ComiketCircle, val color: WebCatalogColor?)

    companion object {
        const val UNKNOWN_HALL_ID = -1

        fun sections(
            groups: Map<String, List<ComiketCircle>>,
            maps: List<ComiketMap>,
            mapIDsByBlockID: Map<Int, Int>,
            isGroupedByColor: Boolean
        ): List<FavoritesHallSection> {
            val entries = if (isGroupedByColor) {
                WebCatalogColor.entries.flatMap { color ->
                    groups[color.value.toString()].orEmpty().map { Entry(it, color) }
                }
            } else {
                groups.values.flatten().sortedBy { it.id }.map { Entry(it, null) }
            }
            val mapIDs = maps.map { it.id }.toSet()
            val entriesByHall = entries.groupBy { entry ->
                mapIDsByBlockID[entry.circle.blockID]?.takeIf { it in mapIDs } ?: UNKNOWN_HALL_ID
            }
            return maps.mapNotNull { map ->
                entriesByHall[map.id]?.let { FavoritesHallSection(map.id, map.name, it) }
            } + listOfNotNull(
                entriesByHall[UNKNOWN_HALL_ID]?.let {
                    FavoritesHallSection(UNKNOWN_HALL_ID, null, it)
                }
            )
        }

        fun headerIndex(
            sections: List<FavoritesHallSection>,
            collapsedHalls: Set<Int>,
            sectionID: Int,
            leadingItemCount: Int
        ): Int = leadingItemCount + sections
            .takeWhile { it.id != sectionID }
            .sumOf { 1 + if (it.id in collapsedHalls) 0 else it.entries.size }
    }
}
