package com.tsubuzaki.circlesgo.wayfinding

import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth

sealed interface RouteDestination {
    data class Circle(val circle: ComiketCircle) : RouteDestination
    data class Booth(val booth: CorporateBooth) : RouteDestination
}

data class RouteRequest(val destination: RouteDestination, val origin: RoutePoint? = null)
