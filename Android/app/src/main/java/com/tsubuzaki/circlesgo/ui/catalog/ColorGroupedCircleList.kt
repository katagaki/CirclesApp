package com.tsubuzaki.circlesgo.ui.catalog

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.HorizontalDivider
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.ListDisplayMode

@Composable
fun ColorGroupedCircleList(
    groups: Map<String, List<ComiketCircle>>,
    displayMode: ListDisplayMode,
    database: CatalogDatabase,
    favorites: FavoritesState,
    showSpaceName: Boolean = false,
    showDay: Boolean = false,
    onSelect: (ComiketCircle) -> Unit,
    isPrivacyMode: Boolean = false,
    showWebCuts: Boolean = false
) {
    Box(modifier = Modifier.fillMaxSize()) {
        LazyColumn(modifier = Modifier.fillMaxSize()) {
            for (color in WebCatalogColor.entries) {
                val circles = groups[color.value.toString()]
                if (circles.isNullOrEmpty()) continue
                if (color == WebCatalogColor.UNCOLORED) {
                    item(key = "uncolored_notice", contentType = "notice") {
                        WebCatalogFavoriteNotice()
                    }
                }
                items(
                    items = circles,
                    key = { circle -> circle.id },
                    contentType = { "circle" }
                ) { circle ->
                    val bgColor = color.backgroundColor().copy(alpha = 0.15f)
                    when (displayMode) {
                        ListDisplayMode.REGULAR -> {
                            Box(modifier = Modifier.background(bgColor)) {
                                CircleListRegularRow(
                                    circle = circle,
                                    database = database,
                                    favorites = favorites,
                                    showSpaceName = showSpaceName,
                                    showDay = showDay,
                                    onClick = { onSelect(circle) },
                                    isPrivacyMode = isPrivacyMode,
                                    showWebCuts = showWebCuts
                                )
                            }
                            HorizontalDivider(
                                modifier = Modifier
                                    .padding(start = 100.dp)
                                    .background(bgColor)
                            )
                        }

                        ListDisplayMode.COMPACT -> {
                            Box(modifier = Modifier.background(bgColor)) {
                                CircleListCompactRow(
                                    circle = circle,
                                    database = database,
                                    favorites = favorites,
                                    showSpaceName = showSpaceName,
                                    showDay = showDay,
                                    onClick = { onSelect(circle) },
                                    isPrivacyMode = isPrivacyMode,
                                    showWebCuts = showWebCuts
                                )
                            }
                            HorizontalDivider(
                                modifier = Modifier
                                    .padding(start = 58.dp)
                                    .background(bgColor)
                            )
                        }
                    }
                }
            }
        }
    }
}
