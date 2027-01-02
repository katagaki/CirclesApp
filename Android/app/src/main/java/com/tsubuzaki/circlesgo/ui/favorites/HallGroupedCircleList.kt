package com.tsubuzaki.circlesgo.ui.favorites

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesHallSection
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.ListDisplayMode
import com.tsubuzaki.circlesgo.ui.catalog.CircleListItem
import com.tsubuzaki.circlesgo.ui.catalog.WebCatalogFavoriteNotice

@Composable
fun HallGroupedCircleList(
    sections: List<FavoritesHallSection>,
    collapsedHalls: Set<Int>,
    onHallToggled: (Int) -> Unit,
    displayMode: ListDisplayMode,
    database: CatalogDatabase,
    favorites: FavoritesState,
    showSpaceName: Boolean,
    showDay: Boolean,
    onSelect: (ComiketCircle) -> Unit,
    isPrivacyMode: Boolean,
    showWebCuts: Boolean
) {
    val state = rememberLazyListState()
    val showsNotice = sections.any { section ->
        section.entries.any { it.color == WebCatalogColor.UNCOLORED }
    }

    LazyColumn(modifier = Modifier.fillMaxSize(), state = state) {
        if (showsNotice) {
            item(
                key = "uncolored_notice",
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
                    CircleListItem(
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
