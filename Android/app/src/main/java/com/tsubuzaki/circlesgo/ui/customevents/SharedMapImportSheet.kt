package com.tsubuzaki.circlesgo.ui.customevents

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.MapSource
import com.tsubuzaki.circlesgo.customevents.SharedMapImportRequest
import com.tsubuzaki.circlesgo.customevents.sharing.MapRelayClient
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapImport
import kotlinx.coroutines.launch
import java.io.File

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SharedMapImportSheet(
    request: SharedMapImportRequest,
    customEvents: CustomEventStore,
    isSignedIn: Boolean,
    onImported: () -> Unit,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val import = remember(request) {
        SharedMapImport(
            request = request,
            customEvents = customEvents,
            relay = MapRelayClient(context),
            workingDirectory = File(context.cacheDir, "map_imports"),
            openFile = context.contentResolver::openInputStream
        )
    }
    val events by customEvents.events.collectAsState()
    val existing = remember(import.shared, import.listing, events) { import.existing }

    val officialMapLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenMultipleDocuments()
    ) { uris ->
        if (uris.isNotEmpty()) scope.launch { import.match(uris.map { MapSource.from(context, it) }) }
    }

    LaunchedEffect(import) { import.load() }
    DisposableEffect(import) { onDispose { import.discard() } }

    ModalBottomSheet(
        onDismissRequest = { if (!import.isImporting) onDismiss() },
        sheetState = rememberModalBottomSheetState(
            skipPartiallyExpanded = true,
            confirmValueChange = { !import.isImporting }
        )
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 24.dp)
                .padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = stringResource(R.string.custom_events_import_shared_title),
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.weight(1f)
                )
                IconButton(onClick = { if (!import.isImporting) onDismiss() }) {
                    Icon(Icons.Default.Close, contentDescription = stringResource(R.string.close))
                }
            }

            val shared = import.shared
            val listing = import.listing
            import.name?.let {
                Text(text = it, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
            }
            if (listing != null) {
                Text(
                    text = stringResource(
                        R.string.custom_events_gallery_match_status,
                        import.matchedCount,
                        listing.maps.size
                    ),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                if (import.hasNoMatch) {
                    Text(
                        text = stringResource(R.string.custom_events_gallery_wrong_map),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.error
                    )
                }
                if (shared?.isComplete != true) {
                    OutlinedButton(
                        onClick = { officialMapLauncher.launch(arrayOf("application/pdf", "image/*")) },
                        enabled = !import.isBusy && !import.isImporting,
                        shape = RoundedCornerShape(24.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(stringResource(R.string.custom_events_gallery_choose_official_map))
                    }
                }
            } else if (shared != null) {
                Text(
                    text = stringResource(
                        R.string.custom_events_import_shared_summary,
                        shared.maps.size,
                        shared.circles.size
                    ),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }

            if (import.isBusy) {
                CircularProgressIndicator(modifier = Modifier.align(Alignment.CenterHorizontally))
            }

            if (shared != null && existing != null) {
                SharedMapDestinationSection(import = import, existing = existing)
            }

            import.error?.let {
                Text(
                    text = stringResource(it),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.error
                )
                if (shared == null && listing == null) {
                    OutlinedButton(
                        onClick = { scope.launch { import.load() } },
                        shape = RoundedCornerShape(24.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(stringResource(R.string.retry))
                    }
                }
            }

            if (shared != null) {
                if (isSignedIn) {
                    Text(
                        text = stringResource(R.string.custom_events_import_account_footer),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Button(
                    onClick = { scope.launch { if (import.import()) onImported() } },
                    enabled = import.canImport(existing),
                    shape = RoundedCornerShape(26.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(52.dp)
                ) {
                    if (import.isImporting) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(20.dp),
                            strokeWidth = 2.dp,
                            color = MaterialTheme.colorScheme.onPrimary
                        )
                    } else {
                        Text(
                            text = stringResource(R.string.custom_events_import_confirm),
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
            }
        }
    }
}
