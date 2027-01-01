package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.heightIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tsubuzaki.circlesgo.R

@Composable
internal fun NaviRouteTotal(totalNeeded: Long, onExpand: (() -> Unit)?) {
    val modifier = if (onExpand != null) {
        Modifier.heightIn(min = 48.dp).clickable(role = Role.Button, onClick = onExpand)
    } else {
        Modifier.semantics(mergeDescendants = true) {}
    }
    Column(
        modifier = modifier,
        horizontalAlignment = Alignment.End,
        verticalArrangement = Arrangement.spacedBy(1.dp, Alignment.CenterVertically)
    ) {
        Text(
            stringResource(R.string.navi_buys_total_needed),
            fontSize = 13.sp, lineHeight = 16.sp,
            fontWeight = FontWeight.Medium, color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Text(
            stringResource(R.string.buys_cost_value, totalNeeded),
            style = MaterialTheme.typography.titleLarge.copy(fontFeatureSettings = "tnum"),
            fontWeight = FontWeight.Bold, lineHeight = 25.sp
        )
    }
}
