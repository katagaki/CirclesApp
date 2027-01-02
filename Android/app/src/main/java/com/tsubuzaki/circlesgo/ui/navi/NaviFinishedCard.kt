package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.UserSelections

@Composable
fun NaviFinishedCard(
    navigator: Navigator,
    database: CatalogDatabase,
    favorites: FavoritesState,
    selections: UserSelections
) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        NaviFinishedSummary(navigator)
        if (navigator.canCircleBack) NaviReturnCard(navigator, database, favorites, selections)
    }
}
