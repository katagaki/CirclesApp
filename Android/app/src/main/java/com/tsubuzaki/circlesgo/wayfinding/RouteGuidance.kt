package com.tsubuzaki.circlesgo.wayfinding

import kotlin.math.abs

data class RouteGuidance(
    val step: RouteStep,
    val stop: RouteStop,
    val turnsBack: Boolean,
    val hallMove: HallMove?,
    val stopHall: String?
) {
    sealed interface HallMove {
        data class Toward(val hall: String) : HallMove
        data class Reenter(val hall: String) : HallMove
        data class Transfer(val origin: String, val destination: String) : HallMove
    }
}

fun PlannedRoute.guidance(index: Int, halls: List<RouteHall>, previousRoute: PlannedRoute? = null): RouteGuidance? {
    val step = steps.getOrNull(index) ?: return null
    val stop = stops.getOrNull(step.stopIndex) ?: return null
    val areas = if (stop.isCorporate) emptyList() else halls
    return RouteGuidance(
        step, stop, turnsBack(index, previousRoute), hallMove(index, areas),
        stop.hallName(areas)
    )
}

private fun PlannedRoute.turnsBack(index: Int, previousRoute: PlannedRoute?): Boolean {
    val step = steps[index]
    val start = step.path.firstOrNull() ?: return false
    val end = step.path.last()
    if (step.isStart || start == end) return false
    for (i in index - 1 downTo -1) {
        val previous = steps.getOrNull(i)
            ?: previousRoute?.steps?.lastOrNull { it.path.firstOrNull() != start } ?: return false
        if (previous.action !is RouteAction.Arrive || (i >= 0 && previous.stopIndex == step.stopIndex)) return false
        val from = previous.path.firstOrNull() ?: return false
        if (from == start) continue
        if (previous.path.last() != start) return false
        val incoming = RoutePoint(start.x - from.x, start.y - from.y)
        val outgoing = RoutePoint(end.x - start.x, end.y - start.y)
        val dot = incoming.x * outgoing.x + incoming.y * outgoing.y
        val cross = incoming.x * outgoing.y - incoming.y * outgoing.x
        // Allow small sidesteps within 45° of reversing course.
        return dot < -abs(cross)
    }
    return false
}

private fun PlannedRoute.hallMove(index: Int, halls: List<RouteHall>): RouteGuidance.HallMove? {
    val step = steps[index]
    return when (step.action) {
        is RouteAction.Exit, is RouteAction.Enter -> {
            val exitIndex = if (step.action is RouteAction.Exit) index else index - 1
            val exit = steps.getOrNull(exitIndex) ?: return null
            val entry = steps.getOrNull(exitIndex + 1) ?: return null
            if (exit.stopIndex != entry.stopIndex) return null
            val from = (exit.action as? RouteAction.Exit)?.hall?.trim().orEmpty()
            val to = (entry.action as? RouteAction.Enter)?.hall?.trim().orEmpty()
            if (from.isEmpty() || to.isEmpty()) return null
            if (from == to) RouteGuidance.HallMove.Reenter(to) else RouteGuidance.HallMove.Transfer(from, to)
        }
        is RouteAction.Turn, is RouteAction.Arrive -> {
            if (halls.size < 2 || step.path.isEmpty()) return null
            val from = halls.hallName(step.path.first()) ?: return null
            val to = halls.hallName(step.path.last()) ?: return null
            if (from != to) RouteGuidance.HallMove.Toward(to) else null
        }
        is RouteAction.Begin, is RouteAction.Entrance -> null
    }
}

fun RouteStop.hallName(halls: List<RouteHall>): String? =
    if (!isCorporate && halls.size > 1) halls.hallName(spaceCenter) else null

fun List<RouteHall>.hallName(point: RoutePoint, isDoor: Boolean = false): String? {
    val across = filter { point.x >= it.rect.minX && point.x < it.rect.maxX }
    val matches = across.filter { point.y >= it.rect.minY && point.y < it.rect.maxY }
        .ifEmpty { if (isDoor) across else emptyList() }
    val left = matches.firstOrNull() ?: return null
    val right = matches.last()
    val boundary = (left.rect.maxX + right.rect.minX) / 2
    return (if (point.x < boundary) left else right).name.trim().ifEmpty { null }
}
