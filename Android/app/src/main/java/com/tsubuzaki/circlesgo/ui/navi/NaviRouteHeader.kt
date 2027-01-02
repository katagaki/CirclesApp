package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tsubuzaki.circlesgo.wayfinding.RouteStep

@Composable
internal fun NaviRouteHeader(step: RouteStep, instruction: String, totalNeeded: Long?, onExpand: (() -> Unit)?) {
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        val stacked = maxWidth < 62.dp + 180.dp * LocalDensity.current.fontScale
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(11.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .background(MaterialTheme.colorScheme.primary, RoundedCornerShape(12.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    AnimatedContent(targetState = step.icon, label = "stepIcon") { icon ->
                        Icon(icon, contentDescription = null, tint = MaterialTheme.colorScheme.onPrimary)
                    }
                }
                AnimatedContent(
                    targetState = instruction, modifier = Modifier.weight(1f),
                    contentAlignment = Alignment.CenterStart, label = "instruction"
                ) { text ->
                    Text(
                        text, style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.SemiBold, lineHeight = 20.sp
                    )
                }
                if (!stacked && totalNeeded != null) NaviRouteTotal(totalNeeded, onExpand)
            }
            if (stacked && totalNeeded != null) NaviRouteTotal(totalNeeded, onExpand)
        }
    }
}
