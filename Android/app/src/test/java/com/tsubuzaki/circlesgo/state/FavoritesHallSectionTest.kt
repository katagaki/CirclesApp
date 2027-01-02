package com.tsubuzaki.circlesgo.state

import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.database.tables.ComiketMap
import com.tsubuzaki.circlesgo.database.types.MapConfiguration
import com.tsubuzaki.circlesgo.database.types.Point
import com.tsubuzaki.circlesgo.database.types.Size
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class FavoritesHallSectionTest {

    private val east = map(1, "東123")
    private val west = map(2, "西12")
    private val south = map(3, "南12")
    private val mapIDsByBlockID = mapOf(10 to 1, 20 to 2)
    private val colors = WebCatalogColor.entries.filter { it != WebCatalogColor.UNCOLORED }
    private val groups = mapOf(
        colors[1].value.toString() to listOf(circle(1, 10), circle(2, 20)),
        colors[0].value.toString() to listOf(circle(3, 10), circle(4, 99))
    )

    private fun sections(isGroupedByColor: Boolean) = FavoritesHallSection.sections(
        groups, listOf(east, west, south), mapIDsByBlockID, isGroupedByColor
    )

    @Test
    fun hallsKeepMapOrderSkipEmptyOnesAndPutUnknownLast() {
        val sections = sections(isGroupedByColor = false)
        assertEquals(listOf("東123", "西12", null), sections.map { it.name })
        assertEquals(
            listOf(listOf(1, 3), listOf(2), listOf(4)),
            sections.map { section -> section.entries.map { it.circle.id } }
        )
        assertNull(sections.first().entries.first().color)
    }

    @Test
    fun colorGroupingOrdersCirclesWithinAHall() {
        val east = sections(isGroupedByColor = true).first()
        assertEquals(listOf(3, 1), east.entries.map { it.circle.id })
        assertEquals(listOf(colors[0], colors[1]), east.entries.map { it.color })
    }

    @Test
    fun headerIndexSkipsCirclesOfCollapsedHalls() {
        val sections = sections(isGroupedByColor = false)
        val unknown = FavoritesHallSection.UNKNOWN_HALL_ID
        assertEquals(5, FavoritesHallSection.headerIndex(sections, emptySet(), unknown, 0))
        assertEquals(4, FavoritesHallSection.headerIndex(sections, setOf(1), unknown, 1))
    }

    private fun map(id: Int, name: String): ComiketMap {
        val configuration = MapConfiguration(Size(0, 0), Point(0, 0))
        return ComiketMap(1, id, name, "", "", configuration, configuration, 0)
    }

    private fun circle(id: Int, blockID: Int) = ComiketCircle(
        eventNumber = 1, id = id, pageNumber = 0, cutIndex = 0, day = 1, blockID = blockID,
        spaceNumber = 1, spaceNumberSuffix = 0, genreID = 0, circleName = "", circleNameKana = "",
        penName = "", bookName = "", url = null, mailAddress = "", supplementaryDescription = "",
        memo = "", updateID = 0, updateData = "", circleMsURL = null, rss = "", updateFlag = 0
    )
}
