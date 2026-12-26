package com.tsubuzaki.circlesgo.ui.customevents

import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.res.stringResource
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.CustomMap
import kotlinx.coroutines.launch

@Composable
fun DeleteMapDialog(eventID: String, map: CustomMap, customEvents: CustomEventStore, onDismiss: () -> Unit) {
    val scope = rememberCoroutineScope()
    var isDeleting by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<Int?>(null) }

    AlertDialog(
        onDismissRequest = { if (!isDeleting) onDismiss() },
        title = { Text(stringResource(R.string.custom_events_delete_map_title)) },
        text = {
            Text(
                error?.let { stringResource(it) }
                    ?: stringResource(R.string.custom_events_delete_map_message, map.hallName)
            )
        },
        confirmButton = {
            TextButton(
                onClick = {
                    isDeleting = true
                    scope.launch {
                        try {
                            customEvents.deleteMap(eventID, map.id)
                            onDismiss()
                        } catch (e: CustomEventException) {
                            error = e.reason.message
                        } finally {
                            isDeleting = false
                        }
                    }
                },
                enabled = !isDeleting
            ) {
                Text(text = stringResource(R.string.delete), color = MaterialTheme.colorScheme.error)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss, enabled = !isDeleting) {
                Text(stringResource(R.string.cancel))
            }
        }
    )
}
