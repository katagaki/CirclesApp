package com.tsubuzaki.circlesgo.ui.map.corporate

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.unit.Dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.tables.CorporateLayout

@Composable
fun CorporateFavoritesLayer(
    layouts: List<CorporateLayout>,
    favoriteColors: Map<Int, WebCatalogColor>,
    canvasWidth: Dp,
    canvasHeight: Dp
) {
    Canvas(modifier = Modifier.size(canvasWidth, canvasHeight)) {
        for (layout in layouts) {
            val color = favoriteColors[layout.boothID] ?: continue
            drawRect(
                color = color.backgroundColor(),
                topLeft = Offset(layout.left * density, layout.top * density),
                size = Size(layout.width * density, layout.height * density),
                alpha = 0.45f
            )
        }
    }
}
