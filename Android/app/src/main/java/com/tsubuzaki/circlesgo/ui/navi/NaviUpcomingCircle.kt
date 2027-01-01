package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.unified.UnifiedRouteCircleCut
import com.tsubuzaki.circlesgo.ui.unified.UnifiedRouteCorporateCut
import com.tsubuzaki.circlesgo.ui.shared.LocalCorporate
import com.tsubuzaki.circlesgo.ui.shared.LocalEvents
import com.tsubuzaki.circlesgo.wayfinding.GuideBuys
import com.tsubuzaki.circlesgo.wayfinding.RouteStop
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * The circle the route is heading to, shown on every step so the visitor always knows
 * where the directions lead.
 */
@Composable
internal fun NaviUpcomingCircle(
    stop: RouteStop,
    isArrival: Boolean,
    navigator: Navigator,
    database: CatalogDatabase,
    favorites: FavoritesState,
    selections: UserSelections,
    unifier: Unifier,
    isCompact: Boolean,
    buys: GuideBuys
) {
    var circle by remember(stop.circleID, stop.isCorporate) { mutableStateOf<ComiketCircle?>(null) }
    LaunchedEffect(stop.circleID, stop.isCorporate) {
        if (stop.isCorporate) return@LaunchedEffect
        circle = withContext(Dispatchers.IO) { database.circles(listOf(stop.circleID)).firstOrNull() }
    }
    val favoriteItems by favorites.wcIDMappedItems.collectAsState()
    val corporate = LocalCorporate.current
    val events = LocalEvents.current
    val memo = if (stop.isCorporate) {
        corporate?.favorite(stop.circleID, events?.displayedEventNumber ?: 0)?.memo?.trim().orEmpty()
    } else {
        favoriteItems?.get(stop.id)?.favorite?.memo?.trim().orEmpty()
    }

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .background(MaterialTheme.colorScheme.surfaceContainerHigh, RoundedCornerShape(20.dp))
            .padding(horizontal = 13.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(11.dp)
    ) {
        if (stop.isCorporate && corporate != null) {
            UnifiedRouteCorporateCut(stop.circleID, database, corporate, unifier)
        } else {
            UnifiedRouteCircleCut(circle, database, favorites, selections, unifier)
        }
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            NaviStopTitle(stop, isArrival, navigator)
            if (memo.isNotEmpty() || (isCompact && buys.previewItems.isNotEmpty())) {
                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.55f))
                if (memo.isNotEmpty()) {
                    val label = stringResource(R.string.navi_favorite_memo)
                    Text(
                        memo, modifier = Modifier.semantics { contentDescription = "$label\n$memo" },
                        style = MaterialTheme.typography.bodyMedium, lineHeight = 19.sp,
                        maxLines = if (isCompact) 3 else Int.MAX_VALUE, overflow = TextOverflow.Ellipsis
                    )
                } else {
                    NaviBuysPreview(buys)
                }
            }
        }
    }
}
