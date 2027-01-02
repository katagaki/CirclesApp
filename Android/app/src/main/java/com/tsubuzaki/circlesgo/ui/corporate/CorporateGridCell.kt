package com.tsubuzaki.circlesgo.ui.corporate

import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.ui.shared.CircleBlockPill
import com.tsubuzaki.circlesgo.ui.shared.CorporateCutImage

@Composable
fun CorporateGridCell(
    booth: CorporateBooth,
    database: CorporateDatabase,
    favoriteColor: WebCatalogColor?,
    isVisited: Boolean,
    onSelect: (CorporateBooth) -> Unit,
    modifier: Modifier = Modifier
) {
    Box(
        modifier = modifier
            .aspectRatio(4f / 3f)
            .border(0.5.dp, MaterialTheme.colorScheme.outlineVariant)
            .clickable { onSelect(booth) }
    ) {
        CorporateCutImage(
            boothID = booth.id,
            database = database,
            favoriteColor = favoriteColor,
            isVisited = isVisited,
            showStatus = true,
            modifier = Modifier.fillMaxSize()
        )
        Box(modifier = Modifier.align(Alignment.BottomEnd).padding(2.dp)) {
            CircleBlockPill(text = booth.boothNumber.toString())
        }
    }
}
