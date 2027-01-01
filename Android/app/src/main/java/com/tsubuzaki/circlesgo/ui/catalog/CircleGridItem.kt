package com.tsubuzaki.circlesgo.ui.catalog

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.GridDisplayMode
import com.tsubuzaki.circlesgo.ui.shared.CircleCutImage

val GridDisplayMode.minCellSize: Dp
    get() = when (this) {
        GridDisplayMode.BIG -> 110.dp
        GridDisplayMode.MEDIUM -> 76.dp
        GridDisplayMode.SMALL -> 48.dp
    }

@Composable
fun CircleGridItem(
    circle: ComiketCircle,
    color: WebCatalogColor?,
    displayMode: GridDisplayMode,
    database: CatalogDatabase,
    favorites: FavoritesState,
    showSpaceName: Boolean,
    showDay: Boolean,
    onClick: () -> Unit,
    isPrivacyMode: Boolean,
    showWebCuts: Boolean
) {
    Box(
        modifier = Modifier
            .padding(0.5.dp)
            .background(color?.backgroundColor()?.copy(alpha = 0.15f) ?: Color.Transparent)
            .clickable(onClick = onClick)
    ) {
        CircleCutImage(
            circle = circle,
            database = database,
            favorites = favorites,
            displayMode = displayMode,
            showSpaceName = showSpaceName,
            showDay = showDay,
            isPrivacyMode = isPrivacyMode,
            showWebCuts = showWebCuts
        )
    }
}
