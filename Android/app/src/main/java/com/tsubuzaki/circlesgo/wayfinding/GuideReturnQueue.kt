package com.tsubuzaki.circlesgo.wayfinding

import kotlinx.serialization.Serializable

@Serializable
data class GuideReturnQueue(
    val pending: List<RouteStop> = emptyList(),
    val currentPass: List<RouteStop> = emptyList(),
    val previousRoute: PlannedRoute? = null,
    private val previousWasReturn: Boolean = false
) {
    val isReturning: Boolean get() = currentPass.isNotEmpty()
    val pendingIDs: Set<Int> get() = pending.mapTo(mutableSetOf()) { it.id }
    val order: Map<Int, Int> get() = currentPass.withIndex().associate { it.value.id to it.index }

    fun passed(step: RouteStep, stop: RouteStop, visited: Set<Int>): GuideReturnQueue {
        if (!step.isArrival) return this
        val remaining = removeVisited(visited)
        if (stop.circleID in visited || remaining.pending.any { it.id == stop.id }) return remaining
        return remaining.copy(pending = remaining.pending + stop)
    }

    fun removeVisited(visited: Set<Int>) = copy(pending = pending.filterNot { it.circleID in visited })

    fun shouldCircleBack(stop: RouteStop) = !isReturning && pending.any { it.id != stop.id }

    fun begin(from: PlannedRoute) = copy(previousRoute = from, previousWasReturn = isReturning, currentPass = pending)

    fun planned(route: PlannedRoute?, targets: Set<Int>?, isNewPass: Boolean): GuideReturnQueue {
        val scheduled = route?.stops?.mapTo(mutableSetOf()) { it.id }.orEmpty()
        val missing = targets.orEmpty() - scheduled - pendingIDs
        return copy(
            previousRoute = if (isNewPass) previousRoute else null,
            pending = pending.filterNot { it.id in scheduled } + currentPass.filter { it.id in missing }
        )
    }

    fun back(stop: RouteStop) = copy(pending = pending.filterNot { it.id == stop.id })

    fun undoReturn(visited: Set<Int>) = GuideReturnQueue(
        pending = currentPass,
        currentPass = if (previousWasReturn) previousRoute?.stops.orEmpty() else emptyList()
    ).removeVisited(visited)
}
