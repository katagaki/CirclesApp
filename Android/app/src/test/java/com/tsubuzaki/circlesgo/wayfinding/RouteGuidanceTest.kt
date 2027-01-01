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
import kotlin.math.abs
import kotlin.math.sqrt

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
    fun chevronsFollowTheActiveAisleAndOutsideCrossing() {
        val route = plan(listOf(16, 8, 9))
        assertEquals(3, route.steps.size)
        val back = RouteStraightener.chevrons(route.legs[1], route.steps[1].path, 11.2)
        assertTrue(back.size >= 2)
        for (mark in back) {
            assertTrue(mark[1].x < mark[0].x)
            assertEquals(55.0, mark[1].y, 0.001)
            assertTrue(mark.all { abs(it.y - 55) + 11.2 * 0.21 / 2 < 11.2 / 2 })
        }
        assertTrue(RouteStraightener.chevrons(route.legs[2], route.steps[2].path, 11.2).isEmpty())

        val transfer = plan(listOf(35), closed = true)
        val crossing = RouteStraightener.chevrons(transfer.legs[0], transfer.steps[1].path, 11.2)
        val concourse = crossing.filter { it[1].y == 105.0 }
        assertTrue(concourse.size >= 2)
        assertTrue(concourse.all { it[1].x > it[0].x })
        assertTrue(crossing.all { it[1].y > 55 })
    }

    @Test
    fun chevronsLeaveSpaceAroundBadgesAndThePin() {
        val path = listOf(RoutePoint(160.0, 55.0), RoutePoint(0.0, 55.0))
        val badge = RoutePoint(80.0, 55.0)
        val marks = RouteStraightener.chevrons(path, path, 11.2, listOf(badge))
        assertTrue(marks.size >= 2)
        assertTrue(marks.any { it[1].x > badge.x })
        assertTrue(marks.any { it[1].x < badge.x })
        assertTrue(marks.flatten().all { abs(it.x - badge.x) > 20 && it.x > 20 && it.x < 140 })
        val crowded = listOf(40.0, 80.0, 120.0).map { RoutePoint(it, 55.0) }
        assertTrue(RouteStraightener.chevrons(path, path, 11.2, crowded).isEmpty())
    }

    @Test
    fun chevronsStayOnTheDrawnLineAndStopAtTheNextTurn() {
        val origin = RoutePoint(0.0, 0.0)
        val leg = listOf(origin, RoutePoint(120.0, 0.0), RoutePoint(120.0, 160.0), RoutePoint(0.0, 160.0))
        val step = listOf(RoutePoint(110.0, 30.0), RoutePoint(110.0, 160.0))
        val marks = RouteStraightener.chevrons(leg, step, 10.0)
        assertTrue(marks.size >= 2)
        for (mark in marks) {
            assertEquals(120.0, mark[1].x, 0.001)
            assertTrue(mark[1].y > mark[0].y)
            assertTrue(mark.all { it.y > 30 && it.y < 160 && abs(it.x - 120) < 4 })
        }
        val diagonal = listOf(origin, RoutePoint(150.0, 150.0))
        val sloped = RouteStraightener.chevrons(diagonal, diagonal, 10.0)
        assertTrue(sloped.size >= 2)
        assertTrue(sloped.flatten().all { abs(it.x - it.y) / sqrt(2.0) < 4 })
        assertTrue(RouteStraightener.chevrons(leg, listOf(origin, origin), 10.0).isEmpty())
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
