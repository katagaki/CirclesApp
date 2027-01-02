package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.ui.shared.CircleBlockPill
import com.tsubuzaki.circlesgo.ui.shared.CircleCutImage
import com.tsubuzaki.circlesgo.ui.shared.CorporateCutImage
import com.tsubuzaki.circlesgo.wayfinding.RouteStop

@Composable
fun NaviReturnRow(
    stop: RouteStop,
    hall: String?,
    circle: ComiketCircle?,
    database: CatalogDatabase,
    favorites: FavoritesState,
    isPrivacyMode: Boolean
) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp).semantics(mergeDescendants = true) {},
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        if (stop.isCorporate) {
            CorporateCutImage(stop.circleID, database.corporate, Modifier.size(64.dp, 48.dp))
        } else {
            Box(Modifier.size(38.dp, 54.dp).clearAndSetSemantics {}) {
                if (circle != null) {
                    CircleCutImage(circle, database, favorites, isPrivacyMode = isPrivacyMode)
                }
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
            CircleBlockPill(listOfNotNull(hall, stop.spaceName).joinToString(" "))
            Text(stop.name, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Medium)
        }
    }
}
