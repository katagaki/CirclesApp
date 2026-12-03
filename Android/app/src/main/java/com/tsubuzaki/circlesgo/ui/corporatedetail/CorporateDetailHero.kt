package com.tsubuzaki.circlesgo.ui.corporatedetail

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.ui.shared.CircleBlockPill
import com.tsubuzaki.circlesgo.ui.shared.CircleBlockPillSize
import com.tsubuzaki.circlesgo.ui.shared.CorporateCutImage

@Composable
fun CorporateDetailHero(
    booth: CorporateBooth,
    database: CorporateDatabase,
    favoriteColor: WebCatalogColor?,
    isVisited: Boolean,
    modifier: Modifier = Modifier
) {
    Box(modifier = modifier.fillMaxWidth().aspectRatio(4f / 3f)) {
        CorporateCutImage(
            boothID = booth.id,
            database = database,
            favoriteColor = favoriteColor,
            isVisited = isVisited,
            showStatus = true,
            modifier = Modifier.fillMaxWidth().aspectRatio(4f / 3f)
        )
        Box(modifier = Modifier.align(Alignment.BottomEnd).padding(6.dp)) {
            CircleBlockPill(text = booth.boothNumber.toString(), size = CircleBlockPillSize.LARGE)
        }
    }
}
