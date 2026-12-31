package com.tsubuzaki.circlesgo.wayfinding

import com.tsubuzaki.circlesgo.data.local.CorporateCache
import com.tsubuzaki.circlesgo.data.local.VisitEntryCache
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.LayoutCatalogMapping
import com.tsubuzaki.circlesgo.database.types.LayoutType
import com.tsubuzaki.circlesgo.state.ComiketHall
import com.tsubuzaki.circlesgo.state.CorporateState
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.VisitsState
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class GuideReturnQueueTest {
    private fun plan(ids: List<Int>, from: Int, ranks: Map<Int, Int> = emptyMap()): PlannedRoute {
        val map = WalkableMap(
            rows = 8, columns = 40, walkable = BooleanArray(320) { it / 40 == 5 },
            clearance = FloatArray(320) { 1f }, stepCost = FloatArray(320) { 1f },
            islandLabels = IntArray(320), islands = emptyList(), doors = emptyList()
        )
        val requests = ids.map { id ->
            RouteStopRequest(
                id, id + 100, "Circle $id", "A$id", RouteRect(id * 10.0, 60.0, 10.0, 10.0),
                opensSideways = false, rank = ranks[id] ?: 0, colorRawValue = 0
            )
        }
        return requireNotNull(RoutePlanner.plan(map, requests, RoutePoint(from * 10.0 + 5, 55.0)))
    }

    private fun session(route: PlannedRoute) = GuideSession(
        eventNumber = 110, mapID = 1, day = 1, favoriteColors = emptyMap(), visitedCircleIDs = emptyList(),
        route = route, stepIndex = 0, origin = route.origin, closures = emptyList(), skippedSpaces = emptyList(),
        isTrapped = false, isFinished = false
    )

    @Test
    fun onlyPassingAnUnvisitedArrivalQueuesIt() {
        val route = plan(listOf(5, 15), 1)
        val stop = route.stops[0]
        var queue = GuideReturnQueue()
        val actions = listOf(
            RouteAction.Entrance("A"), RouteAction.Turn(RouteTurn.LEFT, RoutePassage.Corridor),
            RouteAction.Exit("A"), RouteAction.Enter("B")
        )
        for (action in actions) {
            queue = queue.passed(RouteStep(0, 0, 0, action, emptyList()), stop, emptySet())
        }
        queue = queue.passed(route.steps[0], stop, setOf(stop.circleID))
        assertTrue(queue.pending.isEmpty())
        val beginning = RouteStep(0, 0, 0, RouteAction.Begin, listOf(stop.accessPoint))
        queue = queue.passed(beginning, stop, emptySet()).passed(route.steps[0], stop, emptySet())
        assertEquals(listOf(stop), queue.pending)
    }

    @Test
    fun backAndVisitChangesUndoOnlyTheirOwnSkips() {
        val route = plan(listOf(5, 15, 25), 1)
        var queue = GuideReturnQueue()
        for (index in 0..1) queue = queue.passed(route.steps[index], route.stops[index], emptySet())
        queue = queue.back(route.stops[1])
        assertEquals(setOf(5), queue.pendingIDs)
        queue = queue.passed(route.steps[1], route.stops[1], setOf(105))
        assertEquals(setOf(15), queue.pendingIDs)
        queue = queue.passed(route.steps[2], route.stops[2], setOf(115, 125))
        assertTrue(queue.pending.isEmpty())
        assertFalse(queue.shouldCircleBack(route.stops[2]))
    }

    @Test
    fun returnsInSkipOrderFromTheLastArrivalAndCanStepBackAcrossIt() {
        val route = plan(listOf(5, 15, 25), 1)
        var queue = GuideReturnQueue()
        for ((stop, step) in route.stops.zip(route.steps)) queue = queue.passed(step, stop, emptySet())
        assertTrue(queue.shouldCircleBack(route.stops[2]))
        queue = queue.begin(route)
        val second = plan(listOf(25, 15, 5), 25, queue.order)
        queue = queue.planned(second, queue.pendingIDs, isNewPass = true)
        assertEquals(listOf(5, 15, 25), second.stops.map { it.id })
        assertEquals(route.steps.last().path.last(), second.origin)
        assertTrue(second.guidance(0, emptyList(), queue.previousRoute?.steps?.last())!!.turnsBack)
        assertTrue(queue.isReturning && queue.pending.isEmpty())
        queue = queue.undoReturn(setOf(105)).back(route.stops[2])
        assertEquals(setOf(15), queue.pendingIDs)
        assertFalse(queue.isReturning)
    }

    @Test
    fun lastStopAndRepeatedSkipsWaitForAnExplicitReturn() {
        val route = plan(listOf(5, 15), 1)
        var queue = GuideReturnQueue().passed(route.steps[1], route.stops[1], emptySet())
        assertFalse(queue.shouldCircleBack(route.stops[1]))
        assertEquals(setOf(15), queue.pendingIDs)
        val second = plan(listOf(15), 15)
        queue = queue.begin(route).planned(second, setOf(15), isNewPass = true)
        queue = queue.passed(second.steps[0], second.stops[0], emptySet())
        assertEquals(setOf(15), queue.pendingIDs)
        assertFalse(queue.shouldCircleBack(route.stops[0]))
        queue = queue.begin(second).planned(second, setOf(15), isNewPass = true)
        assertEquals(second, queue.previousRoute)
        queue = queue.undoReturn(emptySet())
        assertTrue(queue.isReturning)
        assertEquals(setOf(15), queue.pendingIDs)
        assertFalse(queue.shouldCircleBack(route.stops[0]))
    }

    @Test
    fun detoursKeepDeferredStopsAndRescheduleAnUnreachableReturn() {
        val route = plan(listOf(5, 15, 25), 1)
        var queue = GuideReturnQueue().passed(route.steps[0], route.stops[0], emptySet())
        queue = queue.planned(plan(listOf(15, 25), 5), setOf(15, 25), isNewPass = false)
        assertEquals(setOf(5), queue.pendingIDs)
        queue = queue.passed(route.steps[1], route.stops[1], emptySet()).begin(route)
        queue = queue.planned(plan(listOf(5, 15), 25), setOf(5, 15), isNewPass = true)
        queue = queue.planned(plan(listOf(15), 25), setOf(5, 15), isNewPass = false)
        assertEquals(setOf(5), queue.pendingIDs)
        assertNull(queue.previousRoute)
        queue = queue.planned(null, setOf(15), isNewPass = false)
        assertEquals(setOf(5, 15), queue.pendingIDs)
        queue = queue.planned(plan(listOf(15), 25), setOf(15), isNewPass = false)
        assertEquals(setOf(5), queue.pendingIDs)
    }

    @Test
    fun savedSessionsKeepTheQueueAndReadOlderRoutes() {
        val route = plan(listOf(5, 15), 1)
        val old = Json.encodeToString(session(route))
        assertFalse(old.contains("returnQueue"))
        assertTrue(Json.decodeFromString<GuideSession>(old).returnQueue.pending.isEmpty())
        val second = plan(listOf(5), 15)
        val queue = GuideReturnQueue().passed(route.steps[0], route.stops[0], emptySet())
            .begin(route).planned(second, setOf(5), isNewPass = true)
        val restored = Json.decodeFromString<GuideSession>(Json.encodeToString(session(second).copy(returnQueue = queue)))
        assertEquals(queue, restored.returnQueue)
        assertEquals(route, restored.returnQueue.previousRoute)
    }

    @Test
    fun navigatorRestoresSkipsAndUsesOnlyVisitsFromThisEvent() = runBlocking {
        val context = RuntimeEnvironment.getApplication()
        val database = CatalogDatabase(context)
        val visits = VisitsState(VisitEntryCache(context))
        val corporate = CorporateState(database.corporate, CorporateCache(context))
        val layouts = mapOf(LayoutCatalogMapping(1, 5, 50, 60, LayoutType.A_ON_LEFT) to listOf(5))
        suspend fun restoredNavigator() = Navigator(context, database, visits, corporate, this).apply {
            resume(110, 1, "East", ComiketHall.EAST_123, 1, layouts)
        }
        val route = plan(listOf(5, 15), 1)
        session(route).save(context)
        visits.markVisited(105, 109)
        corporate.setVisited(105, 110, true)
        val first = restoredNavigator()
        assertFalse(first.hasSavedStops)
        first.skip()
        assertTrue(first.hasSavedStops)
        val next = restoredNavigator()
        assertEquals(1, next.stepIndex)
        assertEquals(setOf(5), next.returnQueue.pendingIDs)
        next.previous()
        assertTrue(next.returnQueue.pending.isEmpty())
        assertFalse(next.hasSavedStops)
        next.setVisited(route.stops[0], 110, true)
        next.skip()
        next.skip()
        assertTrue(next.canCircleBack)
        assertEquals(setOf(15), next.returnQueue.pendingIDs)
        assertEquals(route.steps.last().path.last(), next.currentLocation)
        next.hold(85f, 55f, 40)
        next.setOriginAtHold()
        next.hold(145f, 55f, 40)
        next.closePathAtHold()
        assertFalse(next.isPlanning)
        val pending = restoredNavigator()
        assertTrue(pending.canCircleBack)
        assertEquals(RoutePoint(85.0, 55.0), pending.currentLocation)
        assertEquals(1, pending.activeClosures.size)
        visits.markVisited(115, 110)
        pending.circleBack()
        assertFalse(pending.canCircleBack)
        assertFalse(pending.hasSavedStops)
        assertTrue(pending.isFinished)
        pending.end()
        assertNull(GuideSession.load(context))
    }
}
