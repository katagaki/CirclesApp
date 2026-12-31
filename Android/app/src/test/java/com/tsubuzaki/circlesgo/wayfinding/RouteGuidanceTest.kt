package com.tsubuzaki.circlesgo.wayfinding

import android.content.res.Configuration
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.util.Locale

@RunWith(RobolectricTestRunner::class)
class RouteGuidanceTest {
    private val halls = listOf(
        RouteHall("East 1", RouteRect(0.0, 0.0, 220.0, 90.0)),
        RouteHall("East 2", RouteRect(180.0, 0.0, 220.0, 90.0))
    )

    private fun plan(
        columns: List<Int>,
        areas: List<RouteHall> = halls,
        closed: Boolean = false,
        signOffset: Double = 0.0
    ): PlannedRoute {
        val doors = listOf(14, 26).map {
            RouteDoor(GridPoint(5, it), RouteRect(it * 10.0 + signOffset, 100.0, 10.0, 10.0), RouteDoor.Edge.BOTTOM)
        }
        val map = WalkableMap(
            rows = 12, columns = 40, walkable = BooleanArray(480) { it / 40 == 5 },
            clearance = FloatArray(480) { 1f }, stepCost = FloatArray(480) { 1f },
            islandLabels = IntArray(480), islands = emptyList(), doors = doors
        )
        val requests = columns.mapIndexed { index, column ->
            RouteStopRequest(
                index, index, "Circle $index", "A$column", RouteRect(column * 10.0, 60.0, 10.0, 10.0),
                opensSideways = false, rank = index, colorRawValue = 0
            )
        }
        val closure = RouteClosure.create(RoutePoint(200.0, 55.0), hallBoundaryX = 200.0)
        return requireNotNull(RoutePlanner.plan(
            map, requests, RoutePoint(35.0, 55.0), if (closed) listOf(closure) else emptyList(), areas
        ))
    }

    private fun RouteGuidance.text(locale: Locale = Locale.ENGLISH): String {
        val config = Configuration().apply { setLocale(locale) }
        return instruction(RuntimeEnvironment.getApplication().createConfigurationContext(config))
    }

    @Test
    fun announcesTheOutdoorDestinationBeforeLeavingAndAfterResuming() {
        val route = plan(listOf(35), closed = true)
        val restored = Json.decodeFromString<PlannedRoute>(Json.encodeToString(route))
        assertEquals(3, restored.steps.size)
        for (index in 0..1) {
            val guidance = requireNotNull(restored.guidance(index, halls))
            assertEquals(RouteGuidance.HallMove.Transfer("East 1", "East 2"), guidance.hallMove)
            assertTrue(guidance.text().contains("East 2"))
            assertTrue(guidance.text(Locale.JAPANESE).contains("East 2"))
            assertEquals("East 2", guidance.stopHall)
            assertFalse(guidance.turnsBack)
        }
        assertEquals("Walk ahead, then exit East 1 for East 2", restored.guidance(0, emptyList())?.text())
        assertNull(restored.guidance(2, halls)?.hallMove)
    }

    @Test
    fun usesTheIndoorCellWhenASignFallsOutsideTheHall() {
        val inset = listOf(RouteHall("East 1", RouteRect(140.0, 0.0, 80.0, 90.0)), halls[1])
        val route = plan(listOf(35), inset, closed = true, signOffset = -10.0)
        val exit = requireNotNull(route.guidance(0, inset))
        assertEquals(RouteGuidance.HallMove.Transfer("East 1", "East 2"), exit.hallMove)
    }

    @Test
    fun distinguishesReentryFromAnUnnamedDoor() {
        val single = listOf(RouteHall("East 1", RouteRect(0.0, 0.0, 400.0, 90.0)))
        val detour = plan(listOf(35), single, closed = true)
        val unnamed = plan(listOf(35), emptyList(), closed = true)
        for (index in 0..1) {
            val same = requireNotNull(detour.guidance(index, single))
            assertEquals(RouteGuidance.HallMove.Reenter("East 1"), same.hallMove)
            assertNull(same.stopHall)
            assertTrue(same.text().contains("East 1"))
            assertTrue(same.text(Locale.JAPANESE).contains("戻ります"))
            assertNull(unnamed.guidance(index, emptyList())?.hallMove)
        }
        assertEquals("Walk ahead, then go outside", unnamed.guidance(0, emptyList())?.text())
        assertEquals("Go in at the entrance shown on the map", unnamed.guidance(1, emptyList())?.text())
    }

    @Test
    fun namesIndoorCrossingsAndKeepsArrivalControls() {
        val route = plan(listOf(19, 20, 33))
        assertEquals(3, route.steps.size)
        val crossing = requireNotNull(route.guidance(1, halls))
        assertEquals(RouteGuidance.HallMove.Toward("East 2"), crossing.hallMove)
        assertTrue(crossing.text().contains("East 2"))
        assertTrue(crossing.text().contains("A20"))
        assertTrue(crossing.step.isArrival)
        assertFalse(crossing.turnsBack)
        assertEquals("East 1", route.guidance(0, halls)?.stopHall)
        assertNull(route.guidance(2, halls)?.hallMove)
    }

    @Test
    fun recognizesAReversalEvenAfterTwoStopsAtTheSameSpot() {
        val route = plan(listOf(16, 16, 8, 28, 12))
        val directions = route.steps.indices.map { requireNotNull(route.guidance(it, halls)) }
        assertEquals(listOf(false, false, true, true, true), directions.map { it.turnsBack })
        assertEquals("Stop here for A16", directions[1].text())
        assertEquals("A16はすぐそばです", directions[1].text(Locale.JAPANESE))
        assertNull(directions[2].hallMove)
        assertTrue(directions[2].text().startsWith("Head back"))
        assertTrue(directions[2].text().contains("A8"))
        assertEquals(RouteGuidance.HallMove.Toward("East 1"), directions[4].hallMove)
        assertTrue(directions[4].text(Locale.JAPANESE).contains("East 1へ引き返し"))
    }

    @Test
    fun pointsAlongTheActiveAisleAndOutsidePath() {
        val route = plan(listOf(16, 8, 9))
        assertEquals(3, route.steps.size)
        val back = RouteStraightener.arrow(route.steps[1].path, 40.0)
        assertEquals(3, back.size)
        assertTrue(back[1].x < back[0].x)
        assertEquals(55.0, back[1].y, 0.001)
        assertTrue(RouteStraightener.arrow(route.steps[2].path, 40.0).isEmpty())

        val transfer = plan(listOf(35), closed = true)
        val arrow = RouteStraightener.arrow(transfer.steps[1].path, 40.0)
        assertEquals(3, arrow.size)
        assertTrue(arrow[1].x > arrow[0].x)
        assertEquals(105.0, arrow[1].y, 0.001)
    }

    @Test
    fun returnArrowClearsInterveningStops() {
        val path = listOf(RoutePoint(160.0, 55.0), RoutePoint(0.0, 55.0))
        val badge = RoutePoint(80.0, 55.0)
        val arrow = RouteStraightener.arrow(path, 40.0, listOf(badge))
        assertEquals(3, arrow.size)
        assertTrue(arrow[1].x < arrow[0].x)
        assertTrue(arrow.all { kotlin.math.abs(it.x - badge.x) > 30 })
        val crowded = listOf(RoutePoint(50.0, 55.0), RoutePoint(110.0, 55.0))
        assertTrue(RouteStraightener.arrow(path, 40.0, crowded).isEmpty())
    }

    @Test
    fun leavesUnrelatedTurnsAndCorporateFloorsAlone() {
        val route = plan(listOf(16, 35))
        val approach = route.steps.first()
        val point = approach.path.last()
        val next = RouteStep(
            1, 1, 1, RouteAction.Turn(RouteTurn.LEFT, RoutePassage.Corridor),
            listOf(point, RoutePoint(point.x, point.y + 30))
        )
        val corporate = route.copy(
            stops = route.stops.map { it.copy(isCorporate = true) },
            steps = listOf(approach, next) + route.steps.drop(1)
        )
        val turn = requireNotNull(corporate.guidance(1, halls))
        assertFalse(turn.turnsBack)
        assertTrue(turn.text().contains("turn left"))
        val crossing = requireNotNull(corporate.guidance(2, halls))
        assertNull(crossing.hallMove)
        assertNull(crossing.stopHall)
        assertNull(corporate.guidance(-1, halls))
        assertNull(corporate.guidance(3, halls))
    }
}
