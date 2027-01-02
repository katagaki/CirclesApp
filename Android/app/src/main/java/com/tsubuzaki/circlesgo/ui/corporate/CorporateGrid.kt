package com.tsubuzaki.circlesgo.ui.corporate

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.state.GridDisplayMode

@Composable
fun CorporateGrid(
    booths: List<CorporateBooth>,
    database: CorporateDatabase,
    gridSize: GridDisplayMode,
    favoriteColors: Map<Int, WebCatalogColor>,
    visitedBoothIDs: Set<Int>,
    onSelect: (CorporateBooth) -> Unit
) {
    val minSize = when (gridSize) {
        GridDisplayMode.BIG -> 150.dp
        GridDisplayMode.MEDIUM -> 100.dp
        GridDisplayMode.SMALL -> 64.dp
    }
    LazyVerticalGrid(
        columns = GridCells.Adaptive(minSize),
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(bottom = 96.dp)
    ) {
        items(booths, key = { it.id }) { booth ->
            CorporateGridCell(
                booth = booth,
                database = database,
                favoriteColor = favoriteColors[booth.id],
                isVisited = booth.id in visitedBoothIDs,
                onSelect = onSelect,
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}
