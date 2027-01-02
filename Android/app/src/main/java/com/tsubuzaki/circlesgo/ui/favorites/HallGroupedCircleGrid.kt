package com.tsubuzaki.circlesgo.ui.favorites

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.FloatingToolbarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesHallSection
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.GridDisplayMode
import com.tsubuzaki.circlesgo.ui.catalog.CircleGridItem
import com.tsubuzaki.circlesgo.ui.catalog.WebCatalogFavoriteNotice
import com.tsubuzaki.circlesgo.ui.catalog.minCellSize

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun HallGroupedCircleGrid(
    sections: List<FavoritesHallSection>,
    collapsedHalls: Set<Int>,
    onHallToggled: (Int) -> Unit,
    displayMode: GridDisplayMode,
    database: CatalogDatabase,
    favorites: FavoritesState,
    showSpaceName: Boolean,
    showDay: Boolean,
    onSelect: (ComiketCircle) -> Unit,
    isPrivacyMode: Boolean,
    showWebCuts: Boolean
) {
    val state = rememberLazyGridState()
    val showsNotice = sections.any { section ->
        section.entries.any { it.color == WebCatalogColor.UNCOLORED }
    }

    LazyVerticalGrid(
        columns = GridCells.Adaptive(displayMode.minCellSize),
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(bottom = FloatingToolbarDefaults.ScreenOffset),
        state = state
    ) {
        if (showsNotice) {
            item(
                key = "uncolored_notice",
                span = { GridItemSpan(maxLineSpan) },
                contentType = "notice"
            ) {
                WebCatalogFavoriteNotice()
            }
        }
        for (section in sections) {
            val isCollapsed = section.id in collapsedHalls
            stickyHeader(key = "hall_${section.id}", contentType = "header") {
                FavoritesHallHeader(
                    section = section,
                    isCollapsed = isCollapsed,
                    onClick = {
                        val headerIndex = FavoritesHallSection.headerIndex(
                            sections, collapsedHalls, section.id, if (showsNotice) 1 else 0
                        )
                        if (headerIndex < state.firstVisibleItemIndex) {
                            state.requestScrollToItem(headerIndex)
                        }
                        onHallToggled(section.id)
                    }
                )
            }
            if (!isCollapsed) {
                items(
                    items = section.entries,
                    key = { it.circle.id },
                    contentType = { "circle" }
                ) { entry ->
                    CircleGridItem(
                        circle = entry.circle,
                        color = entry.color,
                        displayMode = displayMode,
                        database = database,
                        favorites = favorites,
                        showSpaceName = showSpaceName,
                        showDay = showDay,
                        onClick = { onSelect(entry.circle) },
                        isPrivacyMode = isPrivacyMode,
                        showWebCuts = showWebCuts
                    )
                }
            }
        }
    }
}
