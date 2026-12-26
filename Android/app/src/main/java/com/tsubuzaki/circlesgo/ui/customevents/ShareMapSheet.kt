package com.tsubuzaki.circlesgo.ui.customevents

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.sharing.EventSharing
import com.tsubuzaki.circlesgo.customevents.sharing.MapRelayClient

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShareMapSheet(
    eventId: String,
    customEvents: CustomEventStore,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val events by customEvents.events.collectAsState()
    val event = events.firstOrNull { it.id == eventId } ?: return
    val sharing = remember(eventId) { EventSharing(eventId, customEvents, MapRelayClient(context)) }
    var includesCircles by remember { mutableStateOf(false) }

    LaunchedEffect(sharing) { sharing.refreshGalleryStatus() }

    ModalBottomSheet(
        onDismissRequest = { if (!sharing.isBusy) onDismiss() },
        sheetState = rememberModalBottomSheetState(
            skipPartiallyExpanded = true,
            confirmValueChange = { !sharing.isBusy }
        )
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 24.dp, end = 12.dp, bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = stringResource(R.string.custom_events_share_title),
                        style = MaterialTheme.typography.headlineSmall,
                        fontWeight = FontWeight.Bold
                    )
                    Text(
                        text = event.name,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                IconButton(onClick = { if (!sharing.isBusy) onDismiss() }) {
                    Icon(
                        imageVector = Icons.Default.Close,
                        contentDescription = stringResource(R.string.close)
                    )
                }
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f, fill = false)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                if (event.circles.isNotEmpty()) {
                    ShareCirclesToggle(
                        count = event.circles.size,
                        isOn = includesCircles,
                        onChange = { includesCircles = it },
                        enabled = !sharing.isBusy
                    )
                }
                ShareFileSection(event = event, sharing = sharing, includesCircles = includesCircles)
                ShareLinkSection(event = event, sharing = sharing, includesCircles = includesCircles)
                PublishMapSection(event = event, sharing = sharing)
            }

            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp)
                    .padding(bottom = 12.dp),
                contentAlignment = Alignment.Center
            ) {
                val note = sharing.error ?: sharing.message
                if (sharing.isBusy) {
                    CircularProgressIndicator(modifier = Modifier.size(24.dp), strokeWidth = 2.dp)
                } else if (note != null) {
                    Text(
                        text = stringResource(note),
                        style = MaterialTheme.typography.bodyMedium,
                        color = if (sharing.error != null) {
                            MaterialTheme.colorScheme.error
                        } else {
                            MaterialTheme.colorScheme.primary
                        }
                    )
                }
            }
        }
    }
}
