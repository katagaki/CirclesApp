package com.tsubuzaki.circlesgo.ui.shared

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.max
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor

@Composable
fun CorporateStatusSquare(
    color: WebCatalogColor?,
    isVisited: Boolean,
    size: Dp,
    modifier: Modifier = Modifier
) {
    Box(
        modifier = modifier
            .size(size)
            .shadow(size * 0.1f, RectangleShape)
            .background(color?.backgroundColor() ?: Color.White)
            .border(max(Dp(1f), size * 0.08f), Color.White),
        contentAlignment = Alignment.Center
    ) {
        if (isVisited) {
            Icon(
                imageVector = Icons.Filled.Check,
                contentDescription = null,
                tint = color?.foregroundColor() ?: Color.Black,
                modifier = Modifier.padding(size * 0.12f)
            )
        }
    }
}
