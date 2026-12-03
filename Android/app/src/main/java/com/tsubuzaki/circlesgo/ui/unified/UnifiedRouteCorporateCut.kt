package com.tsubuzaki.circlesgo.ui.unified

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.CorporateState
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.ui.shared.CorporateCutImage

@Composable
fun UnifiedRouteCorporateCut(
    boothID: Int,
    database: CatalogDatabase,
    corporate: CorporateState,
    unifier: Unifier
) {
    val booths by corporate.booths.collectAsState()
    val booth = booths.firstOrNull { it.id == boothID }
    CorporateCutImage(
        boothID = boothID,
        database = database.corporate,
        modifier = Modifier
            .size(width = 80.dp, height = 60.dp)
            .clickable(enabled = booth != null) { booth?.let { unifier.showCorporateDetail(it) } }
    )
}
