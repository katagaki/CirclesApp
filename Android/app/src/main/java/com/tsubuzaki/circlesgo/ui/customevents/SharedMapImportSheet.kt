package com.tsubuzaki.circlesgo.ui.customevents

import android.graphics.Bitmap
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.MapSourceLoader
import com.tsubuzaki.circlesgo.customevents.SharedMapImportRequest
import com.tsubuzaki.circlesgo.customevents.sharing.MapRelayClient
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapManifest
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapPackage
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SharedMapImportSheet(
    request: SharedMapImportRequest,
    customEvents: CustomEventStore,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var isLoading by remember { mutableStateOf(true) }
    var isImporting by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    var loadedPackage by remember { mutableStateOf<SharedMapPackage?>(null) }
    var galleryManifest by remember { mutableStateOf<SharedMapManifest?>(null) }
    var matchedGalleryBitmaps by remember { mutableStateOf<Map<Int, Bitmap>>(emptyMap()) }
    var galleryMismatch by remember { mutableStateOf(false) }

    val officialMapLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri: Uri? ->
        val manifest = galleryManifest ?: return@rememberLauncherForActivityResult
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            isLoading = true
            galleryMismatch = false
            val pages = MapSourceLoader.loadPages(context, uri)
            val matched = MapRelayClient.matchOfficialPages(manifest, pages)
            if (matched.isEmpty()) {
                galleryMismatch = true
            } else {
                matchedGalleryBitmaps = matchedGalleryBitmaps + matched
            }
            isLoading = false
        }
    }

    LaunchedEffect(request) {
        isLoading = true
        errorMessage = null
        try {
            when (request) {
                is SharedMapImportRequest.FileUri -> {
                    val stream = context.contentResolver.openInputStream(request.uri)
                        ?: throw IllegalStateException("Could not open file")
                    loadedPackage = stream.use { SharedMapPackage.read(it) }
                }
                is SharedMapImportRequest.MapLink -> {
                    loadedPackage = MapRelayClient.downloadMapLink(context, request.id, request.keyBase64)
                }
                is SharedMapImportRequest.Gallery -> {
                    galleryManifest = MapRelayClient.fetchGalleryMap(request.id)
                }
            }
        } catch (e: Exception) {
            errorMessage = e.message ?: "Failed to load shared map"
        } finally {
            isLoading = false
        }
    }

    ModalBottomSheet(
        onDismissRequest = { if (!isImporting) onDismiss() },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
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
                IconButton(onClick = { if (!isImporting) onDismiss() }) {
                    Icon(Icons.Default.Close, contentDescription = stringResource(R.string.close))
                }
            }

            when {
                isLoading -> {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 24.dp),
                        horizontalArrangement = Arrangement.Center
                    ) {
                        CircularProgressIndicator()
                    }
                }
                errorMessage != null -> {
                    Text(
                        text = errorMessage!!,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.error
                    )
                }
                loadedPackage != null -> {
                    val pkg = loadedPackage!!
                    Text(
                        text = pkg.manifest.name,
                        style = MaterialTheme.typography.titleLarge,
                        fontWeight = FontWeight.SemiBold
                    )
                    Text(
                        text = stringResource(
                            R.string.custom_events_import_shared_summary,
                            pkg.manifest.maps.size,
                            pkg.manifest.circles.size
                        ),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Button(
                        onClick = {
                            if (isImporting) return@Button
                            isImporting = true
                            scope.launch {
                                customEvents.importSharedPackage(pkg)
                                isImporting = false
                                onDismiss()
                            }
                        },
                        enabled = !isImporting,
                        shape = RoundedCornerShape(26.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(52.dp)
                    ) {
                        if (isImporting) {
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
                galleryManifest != null -> {
                    val manifest = galleryManifest!!
                    Text(
                        text = manifest.name,
                        style = MaterialTheme.typography.titleLarge,
                        fontWeight = FontWeight.SemiBold
                    )
                    Text(
                        text = stringResource(
                            R.string.custom_events_gallery_match_status,
                            matchedGalleryBitmaps.size,
                            manifest.maps.size
                        ),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    if (galleryMismatch) {
                        Text(
                            text = stringResource(R.string.custom_events_gallery_wrong_map),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.error
                        )
                    }
                    OutlinedButton(
                        onClick = { officialMapLauncher.launch(arrayOf("application/pdf", "image/*")) },
                        shape = RoundedCornerShape(24.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Text(stringResource(R.string.custom_events_gallery_choose_official_map))
                    }
                    Button(
                        onClick = {
                            if (isImporting) return@Button
                            isImporting = true
                            scope.launch {
                                customEvents.importGalleryManifest(manifest, matchedGalleryBitmaps)
                                isImporting = false
                                onDismiss()
                            }
                        },
                        enabled = !isImporting && matchedGalleryBitmaps.isNotEmpty(),
                        shape = RoundedCornerShape(26.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(52.dp)
                    ) {
                        if (isImporting) {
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
}
