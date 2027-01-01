package com.tsubuzaki.circlesgo.ui.corporate

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.StarHalf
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.state.CorporateState
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections

@Composable
fun CorporateFavoritesView(
    corporate: CorporateState,
    database: CorporateDatabase,
    selections: UserSelections,
    unifier: Unifier,
    eventNumber: Int
) {
    val booths by corporate.booths.collectAsState()
    val favorites by corporate.favorites.collectAsState()
    val visits by corporate.visits.collectAsState()
    val gridSize by selections.gridSize.collectAsState()
    val isGroupedByColor by selections.favoritesGroupByColor.collectAsState()
    val visitedBoothIDs = remember(visits, eventNumber) { corporate.visitedBoothIDs(eventNumber) }
    val favoriteColors = remember(favorites, eventNumber) { corporate.favoriteColors(eventNumber) }
    val favoriteBooths = remember(booths, favoriteColors) {
        booths.filter { it.id in favoriteColors }
            .sortedBy { it.boothNumber }
    }

    if (favoriteBooths.isEmpty()) {
        Box(modifier = Modifier.fillMaxSize().padding(32.dp), contentAlignment = Alignment.Center) {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Icon(
                    imageVector = Icons.Filled.StarHalf,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.size(48.dp)
                )
                Text(
                    text = stringResource(R.string.corporate_no_favorites_description),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center
                )
            }
        }
        return
    }

    if (isGroupedByColor) {
        ColorGroupedCorporateGrid(
            booths = favoriteBooths,
            database = database,
            gridSize = gridSize,
            favoriteColors = favoriteColors,
            visitedBoothIDs = visitedBoothIDs,
            onSelect = { unifier.showCorporateDetail(it) }
        )
    } else {
        CorporateGrid(
            booths = favoriteBooths,
            database = database,
            gridSize = gridSize,
            favoriteColors = favoriteColors,
            visitedBoothIDs = visitedBoothIDs,
            onSelect = { unifier.showCorporateDetail(it) }
        )
    }
}
