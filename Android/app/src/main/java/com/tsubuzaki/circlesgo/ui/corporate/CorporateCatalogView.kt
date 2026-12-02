package com.tsubuzaki.circlesgo.ui.corporate

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.state.CorporateState
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections

@Composable
fun CorporateCatalogView(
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
    var searchTerm by rememberSaveable { mutableStateOf("") }

    val displayedBooths = remember(booths, searchTerm) {
        val term = searchTerm.trim()
        if (term.isEmpty()) {
            booths
        } else {
            booths.filter {
                it.name.contains(term, ignoreCase = true) || it.boothNumber.toString().startsWith(term)
            }
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        OutlinedTextField(
            value = searchTerm,
            onValueChange = { searchTerm = it },
            placeholder = { Text(stringResource(R.string.corporate_search_prompt)) },
            leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
            trailingIcon = {
                if (searchTerm.isNotEmpty()) {
                    IconButton(onClick = { searchTerm = "" }) {
                        Icon(Icons.Filled.Close, contentDescription = stringResource(R.string.clear))
                    }
                }
            },
            singleLine = true,
            shape = CircleShape,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 8.dp)
        )
        CorporateGrid(
            booths = displayedBooths,
            database = database,
            gridSize = gridSize,
            favoriteColors = remember(favorites, eventNumber) { corporate.favoriteColors(eventNumber) },
            visitedBoothIDs = remember(visits, eventNumber) { corporate.visitedBoothIDs(eventNumber) },
            onSelect = { unifier.showCorporateDetail(it) }
        )
    }
}
