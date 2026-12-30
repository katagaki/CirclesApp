package com.tsubuzaki.circlesgo.ui.shared

import androidx.compose.foundation.layout.Box
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.DirectionsWalk
import androidx.compose.material.icons.outlined.MyLocation
import androidx.compose.material.icons.outlined.PinDrop
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.res.stringResource
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.route.RouteOriginPicker
import com.tsubuzaki.circlesgo.wayfinding.RouteDestination

@Composable
fun MapActionsMenu(
    destination: RouteDestination?,
    mapper: Mapper,
    database: CatalogDatabase,
    selections: UserSelections,
    unifier: Unifier,
    onLocate: () -> Unit
) {
    val navigator = LocalNavigator.current
    var expanded by remember(destination) { mutableStateOf(false) }
    var isConfirmingReplacement by remember(destination) { mutableStateOf(false) }
    var isChoosingOrigin by rememberSaveable(destination) { mutableStateOf(false) }

    Box {
        IconButton(onClick = { expanded = true }) {
            Icon(
                imageVector = Icons.Outlined.PinDrop,
                contentDescription = stringResource(R.string.map_actions),
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            DropdownMenuItem(
                text = { Text(stringResource(R.string.show_on_map)) },
                leadingIcon = { Icon(Icons.Outlined.MyLocation, contentDescription = null) },
                onClick = {
                    expanded = false
                    onLocate()
                }
            )
            if (destination != null && navigator != null) {
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.route_go_here)) },
                    leadingIcon = { Icon(Icons.AutoMirrored.Filled.DirectionsWalk, contentDescription = null) },
                    onClick = {
                        expanded = false
                        if (navigator.isActive && !navigator.isFinished) {
                            isConfirmingReplacement = true
                        } else {
                            isChoosingOrigin = true
                        }
                    }
                )
            }
        }
    }

    if (isConfirmingReplacement) {
        AlertDialog(
            onDismissRequest = { isConfirmingReplacement = false },
            title = { Text(stringResource(R.string.route_go_here_replace_title)) },
            text = { Text(stringResource(R.string.route_go_here_replace_message)) },
            confirmButton = {
                TextButton(onClick = {
                    isConfirmingReplacement = false
                    isChoosingOrigin = true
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

    if (isChoosingOrigin && destination != null && navigator != null) {
        RouteOriginPicker(
            destination = destination,
            mapper = mapper,
            sourceMapKey = navigator.openMapKey,
            database = database,
            selections = selections,
            onDismiss = { isChoosingOrigin = false }
        ) { point ->
            isChoosingOrigin = false
            navigator.requestDirections(destination, point)
            unifier.openGuide()
        }
    }
}
