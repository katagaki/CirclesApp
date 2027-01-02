package com.tsubuzaki.circlesgo.ui.navi.pip

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.SportsScore
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.ui.navi.icon

@Composable
fun GuidePipIcon(navigator: Navigator) {
    val step = navigator.currentStep
    val (icon, color) = when {
        navigator.isFinished -> Icons.Filled.SportsScore to Color(0xFF28A745)
        navigator.isTrapped -> Icons.Filled.Warning to Color(0xFFFF9500)
        step != null -> step.icon to MaterialTheme.colorScheme.primary
        else -> {
            CircularProgressIndicator(modifier = Modifier.size(32.dp))
            return
        }
    }
    val isStep = !navigator.isFinished && !navigator.isTrapped
    val tint = if (isStep) MaterialTheme.colorScheme.onPrimary else Color.White
    Box(
        modifier = Modifier.size(32.dp).background(color, RoundedCornerShape(10.dp)),
        contentAlignment = Alignment.Center
    ) {
        Icon(icon, contentDescription = null, modifier = Modifier.size(20.dp), tint = tint)
    }
}
