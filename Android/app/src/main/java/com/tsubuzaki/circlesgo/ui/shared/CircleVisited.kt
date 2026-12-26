package com.tsubuzaki.circlesgo.ui.shared

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue

@Composable
fun isCircleVisited(circleID: Int): Boolean {
    val visitsState = LocalVisitsState.current ?: return false
    val events = LocalEvents.current ?: return false
    val visits by visitsState.visits.collectAsState()
    return visits.any { it.circleID == circleID && it.eventNumber == events.displayedEventNumber }
}
