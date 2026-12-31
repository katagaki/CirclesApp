package com.tsubuzaki.circlesgo.ui.unified

import android.icu.text.ListFormatter
import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.navi.NaviBuysCarousel
import com.tsubuzaki.circlesgo.ui.navi.NaviUpcomingCircle
import com.tsubuzaki.circlesgo.ui.navi.icon
import com.tsubuzaki.circlesgo.wayfinding.instruction

@Composable
fun UnifiedRouteStepSection(
    navigator: Navigator,
    database: CatalogDatabase,
    favorites: FavoritesState,
    selections: UserSelections,
    unifier: Unifier,
    buysCache: BuysCache,
    eventNumber: Int
) {
    val guidance = navigator.currentGuidance ?: return
    val stop = guidance.stop
    val directions = guidance.instruction(LocalContext.current)
    val instruction = guidance.stopHall?.let { hall ->
        directions.replace(hall, hall.replace(' ', '\u00A0'))
    } ?: directions
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Box(
                modifier = Modifier
                    .size(48.dp)
                    .background(MaterialTheme.colorScheme.primary, RoundedCornerShape(14.dp)),
                contentAlignment = Alignment.Center
            ) {
                AnimatedContent(targetState = guidance.icon, label = "stepIcon") { icon ->
                    Icon(icon, contentDescription = null, tint = MaterialTheme.colorScheme.onPrimary)
                }
            }
            Column(
                modifier = Modifier.weight(1f).heightIn(min = 48.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterVertically)
            ) {
                if (navigator.returnQueue.isReturning) {
                    Text(
                        stringResource(R.string.route_return_active),
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.primary
                    )
                }
                AnimatedContent(targetState = instruction, label = "instruction") { text ->
                    Text(text, style = MaterialTheme.typography.titleMedium.copy(lineBreak = LineBreak.Heading))
                }
                val pending = navigator.returnQueue.pending
                if (pending.isNotEmpty()) {
                    val locale = LocalConfiguration.current.locales[0]
                    val list = remember(locale) { ListFormatter.getInstance(locale) }
                    val spaces = if (pending.size > 2) "${pending.first().spaceName} +${pending.size - 1}"
                    else list.format(pending.map { it.spaceName })
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(
                            Icons.Filled.Replay, contentDescription = null, modifier = Modifier.size(14.dp),
                            tint = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Text(
                            stringResource(R.string.route_return_pending, spaces),
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
            }
        }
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
        NaviUpcomingCircle(stop, guidance.stopHall, guidance.step.isArrival, navigator, database, favorites, selections, unifier)
        Box(modifier = Modifier.fillMaxWidth()) {
            NaviBuysCarousel(
                if (stop.isCorporate) BuysCache.corporateEntryID(stop.circleID) else stop.circleID,
                eventNumber,
                buysCache
            )
        }
    }
}
