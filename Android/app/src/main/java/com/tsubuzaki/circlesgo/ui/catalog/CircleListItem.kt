package com.tsubuzaki.circlesgo.ui.catalog

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.HorizontalDivider
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.ListDisplayMode

@Composable
fun CircleListItem(
    circle: ComiketCircle,
    color: WebCatalogColor?,
    displayMode: ListDisplayMode,
    database: CatalogDatabase,
    favorites: FavoritesState,
    showSpaceName: Boolean,
    showDay: Boolean,
    onClick: () -> Unit,
    isPrivacyMode: Boolean,
    showWebCuts: Boolean
) {
    val tint = color?.backgroundColor()?.copy(alpha = 0.15f) ?: Color.Transparent
    Column {
        Box(modifier = Modifier.background(tint)) {
            when (displayMode) {
                ListDisplayMode.REGULAR -> CircleListRegularRow(
                    circle = circle,
                    database = database,
                    favorites = favorites,
                    showSpaceName = showSpaceName,
                    showDay = showDay,
                    onClick = onClick,
                    isPrivacyMode = isPrivacyMode,
                    showWebCuts = showWebCuts
                )

                ListDisplayMode.COMPACT -> CircleListCompactRow(
                    circle = circle,
                    database = database,
                    favorites = favorites,
                    showSpaceName = showSpaceName,
                    showDay = showDay,
                    onClick = onClick,
                    isPrivacyMode = isPrivacyMode,
                    showWebCuts = showWebCuts
                )
            }
        }
        HorizontalDivider(
            modifier = Modifier
                .padding(start = if (displayMode == ListDisplayMode.REGULAR) 100.dp else 58.dp)
                .background(tint)
        )
    }
}
