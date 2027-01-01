package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.wayfinding.GuideBuys

@Composable
internal fun NaviBuysPreview(buys: GuideBuys) {
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        buys.previewItems.forEach { item ->
            NaviBuysPreviewRow(item.name, item.cost.toLong())
        }
        if (buys.additionalCount > 0) {
            NaviBuysPreviewRow(stringResource(R.string.navi_buys_more, buys.additionalCount), buys.additionalCost)
        }
    }
}
