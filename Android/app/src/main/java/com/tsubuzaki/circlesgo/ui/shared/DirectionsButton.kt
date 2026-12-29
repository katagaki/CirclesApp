package com.tsubuzaki.circlesgo.ui.shared

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.DirectionsWalk
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.wayfinding.RouteDestination

@Composable
fun DirectionsButton(destination: RouteDestination, unifier: Unifier, modifier: Modifier = Modifier) {
    val navigator = LocalNavigator.current ?: return
    var isConfirmingReplacement by remember { mutableStateOf(false) }

    fun requestDirections() {
        navigator.requestDirections(destination)
        unifier.openGuide()
    }

    Button(
        onClick = {
            if (navigator.isActive && !navigator.isFinished) {
                isConfirmingReplacement = true
            } else {
                requestDirections()
            }
        },
        modifier = modifier.fillMaxWidth()
    ) {
        Icon(
            Icons.AutoMirrored.Filled.DirectionsWalk,
            contentDescription = null,
            modifier = Modifier.size(18.dp)
        )
        Spacer(modifier = Modifier.width(8.dp))
        Text(stringResource(R.string.route_go_here))
    }

    if (isConfirmingReplacement) {
        AlertDialog(
            onDismissRequest = { isConfirmingReplacement = false },
            title = { Text(stringResource(R.string.route_go_here_replace_title)) },
            text = { Text(stringResource(R.string.route_go_here_replace_message)) },
            confirmButton = {
                TextButton(onClick = {
                    isConfirmingReplacement = false
                    requestDirections()
                }) {
                    Text(stringResource(R.string.route_go_here))
                }
            },
            dismissButton = {
                TextButton(onClick = { isConfirmingReplacement = false }) {
                    Text(stringResource(R.string.cancel))
                }
            }
        )
    }
}
