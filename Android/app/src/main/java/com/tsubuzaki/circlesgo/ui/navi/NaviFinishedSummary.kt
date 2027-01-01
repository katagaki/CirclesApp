package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.SportsScore
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.ui.map.MapRouteStopBadge
import com.tsubuzaki.circlesgo.ui.map.MapRouteStopPhase

@Composable
fun NaviFinishedSummary(navigator: Navigator) {
    val savedCount = navigator.returnQueue.pending.size
    val stopCount = navigator.route?.stops?.size ?: 0
    Row(
        modifier = Modifier.padding(end = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(48.dp)
                .background(
                    Brush.verticalGradient(listOf(Color(0xFF4CD964), Color(0xFF28A745))),
                    RoundedCornerShape(14.dp)
                ),
            contentAlignment = Alignment.Center
        ) {
            Icon(Icons.Filled.SportsScore, contentDescription = null, tint = Color.White)
        }
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(
                stringResource(if (savedCount > 0) R.string.navi_finished_saved_title else R.string.navi_finished_title),
                style = MaterialTheme.typography.titleMedium,
                modifier = Modifier.semantics { heading() }
            )
            Row(
                horizontalArrangement = Arrangement.spacedBy(4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                if (savedCount > 0) {
                    MapRouteStopBadge(
                        number = savedCount,
                        phase = MapRouteStopPhase.LATER,
                        size = 18.dp
                    )
                }
                Text(
                    when {
                        savedCount > 0 -> pluralStringResource(R.plurals.route_return_count, savedCount, savedCount)
                        navigator.returnQueue.isReturning -> stringResource(R.string.route_return_complete)
                        else -> pluralStringResource(R.plurals.navi_finished_message, stopCount, stopCount)
                    },
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}
