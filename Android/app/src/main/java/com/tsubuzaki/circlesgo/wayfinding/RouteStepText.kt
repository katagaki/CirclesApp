package com.tsubuzaki.circlesgo.wayfinding

import android.content.Context
import com.tsubuzaki.circlesgo.R

fun RouteGuidance.instruction(context: Context): String {
    if (step.action is RouteAction.Arrive && step.path.size == 1) {
        return context.getString(R.string.route_arrive_here, stop.spaceName)
    }
    val blocks = step.blocks
    val direction = when {
        turnsBack && blocks > 0 -> context.resources.getQuantityString(R.plurals.route_walk_back_blocks, blocks, blocks)
        turnsBack -> context.getString(R.string.route_walk_back)
        blocks > 0 -> context.resources.getQuantityString(R.plurals.route_walk_blocks, blocks, blocks)
        else -> context.getString(R.string.route_walk_ahead)
    }
    val walk = if (hallMove is RouteGuidance.HallMove.Toward) {
        context.getString(R.string.route_walk_toward, direction, hallMove.hall)
    } else direction
    return when (val action = step.action) {
        is RouteAction.Begin -> context.getString(R.string.route_begin, stop.spaceName)
        is RouteAction.Entrance -> if (action.hall.isBlank()) {
            context.getString(R.string.route_entrance)
        } else {
            context.getString(R.string.route_entrance_hall, action.hall.trim())
        }
        is RouteAction.Exit -> when {
            hallMove is RouteGuidance.HallMove.Reenter ->
                context.getString(R.string.route_exit_return, walk, hallMove.hall)
            hallMove is RouteGuidance.HallMove.Transfer ->
                context.getString(R.string.route_exit_transfer, walk, hallMove.origin, hallMove.destination)
            action.hall.isBlank() -> context.getString(R.string.route_exit_unnamed, walk)
            else -> context.getString(R.string.route_exit, walk, action.hall.trim())
        }
        is RouteAction.Enter -> when {
            hallMove is RouteGuidance.HallMove.Reenter -> context.getString(R.string.route_enter_return, hallMove.hall)
            action.hall.isBlank() -> context.getString(R.string.route_enter_unnamed)
            else -> context.getString(R.string.route_enter, action.hall.trim())
        }
        is RouteAction.Turn -> {
            val into = action.into.name(context)
            when (action.turn) {
                RouteTurn.LEFT -> context.getString(R.string.route_turn_left, walk, into)
                RouteTurn.RIGHT -> context.getString(R.string.route_turn_right, walk, into)
                RouteTurn.STRAIGHT -> context.getString(R.string.route_turn_straight, walk, into)
            }
        }
        is RouteAction.Arrive -> when (action.side) {
            RouteSide.LEFT -> context.getString(R.string.route_arrive_left, walk, stop.spaceName)
            RouteSide.RIGHT -> context.getString(R.string.route_arrive_right, walk, stop.spaceName)
            RouteSide.AHEAD -> context.getString(R.string.route_arrive_ahead, walk, stop.spaceName)
        }
    }
}

fun RoutePassage.name(context: Context): String = when (this) {
    is RoutePassage.Corridor -> context.getString(R.string.route_passage_corridor)
    is RoutePassage.CorridorAlong -> context.getString(R.string.route_passage_corridor_along, block)
    is RoutePassage.AisleBetween -> context.getString(R.string.route_passage_aisle_between, left, right)
    is RoutePassage.AisleThrough -> context.getString(R.string.route_passage_aisle_through, block)
}
