package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.state.Navigator

@Composable
fun NaviStepToolbar(navigator: Navigator) {
    val isOnStep = navigator.currentStep != null && !navigator.isFinished && !navigator.isTrapped && !navigator.isPlanning
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        NaviEndButton(navigator)
        Spacer(modifier = Modifier.weight(1f))
        OutlinedButton(
            onClick = { navigator.reportBlocked() },
            enabled = isOnStep && navigator.canReportBlocked
        ) {
            Text(stringResource(R.string.route_blocked))
        }
        FilledTonalIconButton(
            onClick = { navigator.previous() },
            enabled = navigator.canGoBack
        ) {
            Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = stringResource(R.string.route_previous))
        }
        NaviNextButton(navigator, isOnStep)
    }
    navigator.skipCandidate?.let { stop ->
        AlertDialog(
            onDismissRequest = navigator::cancelSkip,
            title = {
                Text(
                    stringResource(R.string.route_skip_title, stop.spaceName),
                    style = MaterialTheme.typography.titleLarge.copy(fontSize = 20.sp, lineBreak = LineBreak.Heading)
                )
            },
            text = { Text(stringResource(R.string.route_skip_message)) },
            confirmButton = {
                TextButton(onClick = { navigator.next(confirmingSkip = stop) }) {
                    Text(stringResource(R.string.route_skip))
                }
            },
            dismissButton = {
                TextButton(onClick = navigator::cancelSkip) {
                    Text(stringResource(R.string.cancel))
                }
            }
        )
    }
}
