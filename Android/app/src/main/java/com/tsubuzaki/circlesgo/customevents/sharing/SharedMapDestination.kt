package com.tsubuzaki.circlesgo.customevents.sharing

sealed interface SharedMapDestination {
    data object NewEvent : SharedMapDestination

    /** Updates an event, as long as it would still do what the user was told it would. */
    data class Update(val eventID: String, val agreedStatus: SharedMapStatus) : SharedMapDestination
}
