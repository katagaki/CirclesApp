package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.wayfinding.hallName
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
fun NaviReturnCard(
    navigator: Navigator,
    database: CatalogDatabase,
    favorites: FavoritesState,
    selections: UserSelections
) {
    if (navigator.returnUnavailable) {
        Text(
            stringResource(R.string.route_return_unavailable),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
    val stops = navigator.returnQueue.pending
    val isPrivacyMode by selections.isPrivacyMode.collectAsState()
    val circles by produceState<Map<Int, ComiketCircle>>(emptyMap(), database, stops) {
        val ids = stops.filterNot { it.isCorporate }.map { it.circleID }
        value = withContext(Dispatchers.IO) { database.circles(ids).associateBy { it.id } }
    }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(
            stringResource(R.string.route_return_title),
            style = MaterialTheme.typography.labelLarge,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = 14.dp).semantics { heading() }
        )
        Surface(
            shape = RoundedCornerShape(20.dp),
            color = MaterialTheme.colorScheme.surfaceContainerHigh
        ) {
            Column(modifier = Modifier.padding(horizontal = 14.dp)) {
                stops.forEachIndexed { index, stop ->
                    key(stop.id) {
                        if (index > 0) HorizontalDivider()
                        NaviReturnRow(
                            stop, stop.hallName(navigator.halls), circles[stop.circleID],
                            database, favorites, isPrivacyMode
                        )
                    }
                }
            }
        }
    }
}
