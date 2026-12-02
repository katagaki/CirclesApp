package com.tsubuzaki.circlesgo.ui.corporate

import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.state.GridDisplayMode
import com.tsubuzaki.circlesgo.ui.shared.CircleBlockPill
import com.tsubuzaki.circlesgo.ui.shared.CorporateCutImage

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
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .aspectRatio(4f / 3f)
                    .border(0.5.dp, MaterialTheme.colorScheme.outlineVariant)
                    .clickable { onSelect(booth) }
            ) {
                CorporateCutImage(
                    boothID = booth.id,
                    database = database,
                    favoriteColor = favoriteColors[booth.id],
                    isVisited = booth.id in visitedBoothIDs,
                    showStatus = true,
                    modifier = Modifier.fillMaxSize()
                )
                Box(modifier = Modifier.align(Alignment.BottomEnd).padding(2.dp)) {
                    CircleBlockPill(text = booth.boothNumber.toString())
                }
            }
        }
    }
}
