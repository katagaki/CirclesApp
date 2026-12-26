package com.tsubuzaki.circlesgo.ui.customevents

import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.EventDeletion
import com.tsubuzaki.circlesgo.customevents.EventDeletion.Step
import com.tsubuzaki.circlesgo.customevents.sharing.MapRelayClient
import kotlinx.coroutines.launch

@Composable
fun DeleteEventDialog(event: CustomEvent, customEvents: CustomEventStore, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val deletion = remember(event.id) { EventDeletion(event.id, customEvents, MapRelayClient(context)) }
    val step = deletion.step
    val hasFailedWithdrawal = step == Step.WITHDRAW_FAILED

    LaunchedEffect(step) {
        if (step == Step.DONE) onDismiss()
    }

    AlertDialog(
        onDismissRequest = { if (step != Step.WORKING) onDismiss() },
        title = {
            Text(
                stringResource(
                    if (hasFailedWithdrawal) R.string.custom_events_withdraw_failed_title
                    else R.string.custom_events_delete_event_title
                )
            )
        },
        text = {
            Text(
                when {
                    hasFailedWithdrawal -> stringResource(R.string.custom_events_withdraw_failed_message)
                    step == Step.DELETE_FAILED -> stringResource(R.string.custom_events_error_could_not_save)
                    event.isPublished ->
                        stringResource(R.string.custom_events_delete_event_published_message, event.name)
                    else -> stringResource(R.string.custom_events_delete_event_message, event.name)
                }
            )
        },
        confirmButton = {
            when (step) {
                Step.WORKING, Step.DONE -> CircularProgressIndicator(
                    modifier = Modifier.size(24.dp),
                    strokeWidth = 2.dp
                )
                Step.WITHDRAW_FAILED -> Row {
                    TextButton(onClick = { scope.launch { deletion.delete(leavesSharedCopies = true) } }) {
                        Text(
                            text = stringResource(R.string.custom_events_withdraw_failed_delete),
                            color = MaterialTheme.colorScheme.error
                        )
                    }
                    TextButton(onClick = { scope.launch { deletion.delete() } }) {
                        Text(stringResource(R.string.retry))
                    }
                }
                Step.CONFIRM, Step.DELETE_FAILED -> TextButton(onClick = { scope.launch { deletion.delete() } }) {
                    Text(text = stringResource(R.string.delete), color = MaterialTheme.colorScheme.error)
                }
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss, enabled = step != Step.WORKING) {
                Text(stringResource(R.string.cancel))
            }
        }
    )
}
