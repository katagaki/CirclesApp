package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.wayfinding.RouteStop

@Composable
fun NaviVisitToggle(stop: RouteStop, navigator: Navigator) {
    val event = navigator.activeEventNumber ?: return
    val visited = if (stop.isCorporate) {
        val visits by navigator.boothVisits.collectAsState()
        visits.any { it.eventNumber == event && it.boothID == stop.circleID }
    } else {
        val visits by navigator.circleVisits.collectAsState()
        visits.any { it.eventNumber == event && it.circleID == stop.circleID }
    }
    Row(
        modifier = Modifier.heightIn(min = 48.dp).toggleable(visited, role = Role.Switch) {
            navigator.setVisited(stop, event, it)
        },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Switch(checked = visited, onCheckedChange = null)
        Text(stringResource(R.string.route_mark_visited), style = MaterialTheme.typography.labelLarge)
    }
}
