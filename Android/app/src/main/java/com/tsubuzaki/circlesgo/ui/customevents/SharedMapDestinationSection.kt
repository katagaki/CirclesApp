package com.tsubuzaki.circlesgo.ui.customevents

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapImport
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapStatus

/** Asks whether a map the user already has should update it or be added beside it. */
@Composable
fun SharedMapDestinationSection(import: SharedMapImport, existing: CustomEvent) {
    val choice = import.choice

    Surface(
        shape = RoundedCornerShape(16.dp),
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        modifier = Modifier.fillMaxWidth()
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Text(
                text = stringResource(R.string.custom_events_import_choose_event),
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.SemiBold
            )
            Column(modifier = Modifier.selectableGroup()) {
                for (option in SharedMapImport.Choice.entries) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(min = 48.dp)
                            .selectable(
                                selected = choice == option,
                                enabled = !import.isImporting,
                                role = Role.RadioButton,
                                onClick = { import.choice = option }
                            ),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        RadioButton(selected = choice == option, onClick = null)
                        Text(
                            text = when (option) {
                                SharedMapImport.Choice.UPDATE ->
                                    stringResource(R.string.custom_events_import_update_event, existing.name)
                                SharedMapImport.Choice.NEW_EVENT ->
                                    stringResource(R.string.custom_events_import_new_event)
                            },
                            style = MaterialTheme.typography.bodyLarge,
                            modifier = Modifier.padding(start = 12.dp)
                        )
                    }
                }
            }
            if (choice == SharedMapImport.Choice.UPDATE) {
                val note = if (import.shared?.isComplete == false) {
                    R.string.custom_events_error_incomplete
                } else {
                    when (import.status(existing)) {
                        SharedMapStatus.UPDATE -> R.string.custom_events_import_status_update
                        SharedMapStatus.UP_TO_DATE -> R.string.custom_events_import_status_up_to_date
                        SharedMapStatus.REPLACES_EDITS -> R.string.custom_events_import_status_replaces_edits
                        SharedMapStatus.OLDER -> R.string.custom_events_import_status_older
                        null -> null
                    }
                }
                if (note != null) {
                    Text(
                        text = stringResource(note),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(top = 4.dp)
                    )
                }
            }
        }
    }
}
