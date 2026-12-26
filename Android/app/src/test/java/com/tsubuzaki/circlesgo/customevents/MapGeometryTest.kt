package com.tsubuzaki.circlesgo.customevents

import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapDestination
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapStatus
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.DataFetcher
import com.tsubuzaki.circlesgo.database.tables.LayoutCatalogMapping
import com.tsubuzaki.circlesgo.database.types.LayoutType
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.PopoverData
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.state.layoutAt
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class MapGeometryTest {

    private val store = CustomEventStore(context)

    private fun open(event: CustomEvent) = CatalogDatabase(context).apply {
        setTextDatabaseFile(store.textDatabaseFile(event.eventNumber))
        setImageDatabaseFile(store.imageDatabaseFile(event.eventNumber))
    }

    private suspend fun <T> reading(event: CustomEvent, block: suspend (CatalogDatabase) -> T): T {
        val database = open(event)
        return try {
            block(database)
        } finally {
            database.disconnect()
        }
    }

    private suspend fun layouts(event: CustomEvent): List<LayoutCatalogMapping> = reading(event) {
        DataFetcher(it.getTextDatabase()).layoutMappings(1, useHighResolutionMaps = true)
    }

    @Test
    fun aReducedImageTakesItsAreasAlong() = runBlocking {
        val event = store.importEvent(
            "Wide",
            page(
                image(4800, 1200),
                spaces = listOf(
                    space(1, "A", 1, 4000, 400),
                    space(2, "", 0, 0, 1000, 1600, 200),
                    space(3, "", 0, 4700, 0, 100, 1200)
                )
            )
        )
        val map = event.maps.single()
        assertEquals(3600 to 900, map.imageWidth to map.imageHeight)
        assertEquals(3600 to 900, store.mapImage(map)!!.let { it.width to it.height })
        assertEquals(30, map.spaceSize)
        assertEquals(
            listOf(listOf(3000, 300, 30, 30), listOf(0, 750, 1200, 150), listOf(3525, 0, 75, 900)),
            map.spaces.map { listOf(it.x, it.y, it.width, it.height) }
        )
        val shared = otherDevice().importSharedPackage(
            store.shared(event),
            SharedMapDestination.NewEvent
        )
        assertEquals(map.spaces, shared.maps.single().spaces)
    }

    @Test
    fun wideAndTallAreasCanBeTappedUpToTheirEdges() = runBlocking {
        val event = store.importEvent(
            "Stages",
            page(
                spaces = listOf(
                    space(1, "", 0, 0, 0, 200, 40),
                    space(2, "", 0, 216, 56, 40, 200),
                    space(3, "A", 1, 100, 10, 20, 20)
                )
            )
        )
        val layouts = layouts(event).associateWith { listOf(1) }
        assertEquals(1, layouts.layoutAt(199f, 39f, 40)?.blockID)
        assertEquals(2, layouts.layoutAt(255f, 255f, 40)?.blockID)
        assertEquals(3, layouts.layoutAt(110f, 20f, 40)?.blockID)
        assertNull(layouts.layoutAt(210f, 20f, 40))
        val half = layouts.keys.single { it.blockID == 1 }.rect(40, 1, 2)
        assertEquals(100f to 200f, half.left to half.right)
    }

    @Test
    fun aCatalogHallDoesNotTakeACustomMapsSpaceSize() = runBlocking {
        val event = store.importEvent("Fes")
        assertEquals(40, store.spaceSize(event.eventNumber, 1))
        assertNull(store.spaceSize(106, 1))
    }

    @Test
    fun replacingAPageOrMovingABoothChangesWhatTheMapShows() = runBlocking {
        val event = store.importEvent("Fes")
        val selections = UserSelections(context)
        val mapper = Mapper()
        selections.setMap(reading(event) { it.maps().single() })
        val before = selections.map.value!!
        mapper.setLayouts(layouts(event).associateWith { emptyList() })
        val old = mapper.layouts.value.keys.first { it.spaceNumber == 1 }
        mapper.setPopoverData(PopoverData(old, emptyList()))

        store.updateSpaces(
            event.id, 1,
            event.maps.single().spaces.map { MapArea.fromSpace(it.copy(x = it.x + 90), 40) }
        )
        mapper.setLayouts(layouts(event).associateWith { emptyList() })
        assertEquals(100, mapper.layouts.value.keys.first { it.spaceNumber == 1 }.positionX)
        assertNull(mapper.popoverData.value)

        val source = otherDevice()
        val replacement = source.importSharedPackage(
            store.shared(store.event(event.id)),
            SharedMapDestination.NewEvent
        )
        val shared = source.shared(replacement)
        val status = SharedMapStatus.of(shared, store.event(event.id))
        store.importSharedPackage(
            shared,
            SharedMapDestination.Update(event.id, status)
        )
        selections.setMap(reading(event) { it.maps().single() })
        assertEquals(before.id, selections.map.value!!.id)
        assertNotEquals(before.filename, selections.map.value!!.filename)
    }

    @Test
    fun theFirstCircleClosesThePopoverOfAnEmptyBooth() {
        val layout = LayoutCatalogMapping(1, 1, 10, 10, LayoutType.A_ON_LEFT, 40, 40)
        val mapper = Mapper()
        mapper.setLayouts(mapOf(layout to emptyList()))
        mapper.setPopoverData(PopoverData(layout, emptyList()))
        mapper.setLayouts(mapOf(layout to listOf(1)))
        assertNull(mapper.popoverData.value)
        mapper.setPopoverData(PopoverData(layout, listOf(1)))
        mapper.setLayouts(mapOf(layout to listOf(1)))
        assertTrue(mapper.popoverData.value != null)
    }
}
