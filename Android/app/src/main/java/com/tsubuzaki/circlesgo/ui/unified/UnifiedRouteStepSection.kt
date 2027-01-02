package com.tsubuzaki.circlesgo.ui.unified

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.navi.NaviBuysCarousel
import com.tsubuzaki.circlesgo.ui.navi.NaviRouteHeader
import com.tsubuzaki.circlesgo.ui.navi.NaviUpcomingCircle
import com.tsubuzaki.circlesgo.ui.shared.LocalSharedBuys
import com.tsubuzaki.circlesgo.wayfinding.GuideBuys

@Composable
fun UnifiedRouteStepSection(
    navigator: Navigator,
    database: CatalogDatabase,
    favorites: FavoritesState,
    selections: UserSelections,
    unifier: Unifier,
    buysCache: BuysCache,
    eventNumber: Int,
    onExpand: (() -> Unit)?
) {
    val step = navigator.currentStep ?: return
    val stop = navigator.currentStop ?: return
    val instruction = navigator.currentInstruction ?: return
    val circleID = if (stop.isCorporate) BuysCache.corporateEntryID(stop.circleID) else stop.circleID
    val buysVersion by buysCache.version.collectAsState()
    val ownItems = remember(buysCache, circleID, eventNumber, buysVersion) {
        buysCache.entry(circleID, eventNumber)?.items.orEmpty()
    }
    val session = LocalSharedBuys.current?.takeIf { it.isActive }
    val buys = GuideBuys(circleID, ownItems, session?.items.orEmpty(), session?.actorPid)
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        NaviRouteHeader(step, instruction, if (buys.isEmpty) null else buys.totalNeeded, onExpand)
        if (navigator.skippedSpaces.isNotEmpty()) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    Icons.Filled.Warning,
                    contentDescription = null,
                    modifier = Modifier.size(14.dp),
                    tint = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Text(
                    stringResource(R.string.route_skipped, navigator.skippedSpaces.joinToString("、")),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
        NaviUpcomingCircle(
            stop, step.isArrival, navigator, database, favorites, selections, unifier,
            isCompact = onExpand != null, buys = buys
        )
        if (onExpand == null && !buys.isEmpty) {
            NaviBuysCarousel(buys, eventNumber, buysCache)
        }
    }
}
