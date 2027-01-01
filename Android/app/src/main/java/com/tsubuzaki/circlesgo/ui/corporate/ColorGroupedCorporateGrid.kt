package com.tsubuzaki.circlesgo.ui.corporate

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.state.GridDisplayMode

@Composable
fun ColorGroupedCorporateGrid(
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
    val groups = remember(booths, favoriteColors) {
        booths.groupBy { favoriteColors[it.id] ?: WebCatalogColor.UNCOLORED }
    }

    BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
        val columns = (maxWidth / minSize).toInt().coerceAtLeast(1)

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = 96.dp)
        ) {
            for (color in WebCatalogColor.entries) {
                val colorBooths = groups[color] ?: continue
                items(
                    items = colorBooths.chunked(columns),
                    key = { row -> row.first().id }
                ) { row ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(color.backgroundColor().copy(alpha = 0.15f))
                    ) {
                        for (booth in row) {
                            key(booth.id) {
                                CorporateGridCell(
                                    booth = booth,
                                    database = database,
                                    favoriteColor = color,
                                    isVisited = booth.id in visitedBoothIDs,
                                    onSelect = onSelect,
                                    modifier = Modifier.weight(1f)
                                )
                            }
                        }
                        if (row.size < columns) {
                            Spacer(modifier = Modifier.weight((columns - row.size).toFloat()))
                        }
                    }
                }
            }
        }
    }
}
