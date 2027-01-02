package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.state.Navigator

@Composable
fun NaviNextButton(navigator: Navigator, isOnStep: Boolean) {
    val restart = navigator.canCircleBack
    val label = stringResource(if (restart) R.string.route_return_start else R.string.route_next)
    val icon = if (restart) Icons.Filled.Replay else Icons.AutoMirrored.Filled.ArrowForward
    FilledTonalButton(
        onClick = { if (restart) navigator.circleBack() else navigator.next() },
        enabled = isOnStep || (restart && !navigator.isPlanning)
    ) {
        BoxWithConstraints {
            val gap = 4.dp
            val iconSize = 18.dp
            val textWidth = rememberTextMeasurer().measure(label, LocalTextStyle.current).size.width
            if (with(LocalDensity.current) { textWidth.toDp() } + gap + iconSize <= maxWidth) {
                Row(horizontalArrangement = Arrangement.spacedBy(gap), verticalAlignment = Alignment.CenterVertically) {
                    Text(label)
                    Icon(icon, contentDescription = null, modifier = Modifier.size(iconSize))
                }
            } else {
                Icon(icon, contentDescription = label)
            }
        }
    }
}
