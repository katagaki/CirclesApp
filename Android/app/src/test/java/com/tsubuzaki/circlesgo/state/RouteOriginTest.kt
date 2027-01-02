package com.tsubuzaki.circlesgo.state

import android.content.Context
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.data.local.CorporateCache
import com.tsubuzaki.circlesgo.data.local.VisitEntryCache
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.DataFetcher
import com.tsubuzaki.circlesgo.database.tables.LayoutCatalogMapping
import com.tsubuzaki.circlesgo.database.types.LayoutType
import com.tsubuzaki.circlesgo.ui.route.RouteOriginMap
import com.tsubuzaki.circlesgo.wayfinding.GuideSession
import com.tsubuzaki.circlesgo.wayfinding.RouteDestination
import com.tsubuzaki.circlesgo.wayfinding.RoutePoint
import com.tsubuzaki.circlesgo.wayfinding.RouteRect
import com.tsubuzaki.circlesgo.wayfinding.corporateFloors
import kotlinx.coroutines.job
import kotlinx.coroutines.joinAll
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.File

@RunWith(RobolectricTestRunner::class)
class RouteOriginTest {
    @Test
    fun newTapOverridesThePreviousStepOnALowResolutionMap() = runBlocking {
        val context: Context = RuntimeEnvironment.getApplication()
        fun demoFile(name: String) = File(context.cacheDir, name).apply {
            context.assets.open("demo/$name").use { input ->
                outputStream().use { output -> input.copyTo(output) }
            }
        }
        val database = CatalogDatabase(context)
        database.setTextDatabaseFile(demoFile("webcatalog999.db"))
        database.setImageDatabaseFile(demoFile("webcatalog999Image1.db"))
        try {
            val navigator = Navigator(
                context, database, VisitsState(VisitEntryCache(context)),
                CorporateState(database.corporate, CorporateCache(context)), this
            )
            val fetcher = DataFetcher(database.getTextDatabase())
            val circle = database.circles(listOf(9)).single()
            val destination = RouteDestination.Circle(circle)
            val picker = checkNotNull(RouteOriginMap.load(destination, database))
            val mapID = checkNotNull(fetcher.mapID(circle.blockID))
            assertEquals(Navigator.mapKey(mapID, circle.day), picker.key)
            val map = database.maps().first { it.id == mapID }
            val hall = checkNotNull(ComiketHall.fromValue(map.filename))
            val displayed = checkNotNull(database.mapImage(hall.value, circle.day, false))
            assertEquals(displayed.width * 2, picker.image.width)
            assertEquals(displayed.height * 2, picker.image.height)
            val layouts = fetcher.layoutMappings(mapID, useHighResolutionMaps = false)
            val guide = Navigator.GuideContext(
                circle.eventNumber, mapID, map.name, hall, circle.day,
                fetcher.layoutCatalogMappingToWebCatalogIDs(layouts, circle.day),
                mapOf(checkNotNull(circle.extendedInformation).webCatalogID to WebCatalogColor.UNCOLORED),
                emptyList(), null
            )
            navigator.start(guide, RoutePoint(455.0, 665.0))
            coroutineContext.job.children.toList().joinAll()
            navigator.next()
            assertTrue(navigator.stepIndex > 0)
            val tap = RoutePoint(235.0, 665.0)
            assertNotEquals(tap, navigator.currentLocation)
            navigator.requestDirections(destination, tap)
            val request = checkNotNull(navigator.requestedDirections)
            navigator.clearRequestedDirections()
            navigator.start(guide, request.origin)
            coroutineContext.job.children.toList().joinAll()
            assertEquals(tap, navigator.origin)
            assertEquals(tap, navigator.route?.origin)
            assertEquals(tap, navigator.currentLocation)
            assertEquals(circle.id, navigator.currentStop?.circleID)
            assertEquals(tap, GuideSession.load(context)?.origin)
        } finally {
            database.disconnect()
        }
    }

    @Test
    fun stackedBoothHallsUseSeparateStartingAreas() {
        val floors = corporateFloors(listOf(
            RouteRect(40.0, 510.0, 100.0, 80.0),
            RouteRect(40.0, 20.0, 100.0, 180.0),
            RouteRect(160.0, 80.0, 100.0, 40.0),
            RouteRect(40.0, 310.0, 100.0, 40.0)
        ))
        assertEquals(2, floors.size)
        assertTrue(320.0 in floors.first())
        assertTrue(430.0 !in floors.first())
        assertTrue(430.0 in floors.last())
        assertTrue(600.0 in floors.last())
    }

    @Test
    fun ordinaryMapTapsStillToggleTheCirclePopover() {
        val mapper = Mapper()
        val layout = LayoutCatalogMapping(1, 2, 20, 40, LayoutType.A_ON_RIGHT)
        mapper.setLayouts(mapOf(layout to listOf(101, 102)))
        mapper.togglePopoverAt(25f, 45f, 20)
        val popover = checkNotNull(mapper.popoverData.value)
        assertEquals(listOf(101, 102), popover.webCatalogIDs)
        assertTrue(popover.reversed)
        mapper.togglePopoverAt(25f, 45f, 20)
        assertNull(mapper.popoverData.value)
        mapper.togglePopoverAt(30f, 50f, 20)
        mapper.togglePopoverAt(0f, 0f, 20)
        assertNull(mapper.popoverData.value)
    }
}
