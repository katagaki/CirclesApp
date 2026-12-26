package com.tsubuzaki.circlesgo.ui.customevents

import android.graphics.Bitmap
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.customevents.AddCircleRequest
import com.tsubuzaki.circlesgo.customevents.BoundedImage
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.CustomMapSpace
import com.tsubuzaki.circlesgo.state.UserSelections
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private const val MAX_CUT_SIDE = 2048

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AddCircleSheet(
    request: AddCircleRequest,
    customEvents: CustomEventStore,
    selections: UserSelections,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val editing = request.editingCircle
    val isEditing = editing != null

    val event = remember(request, customEvents.activeEvent) {
        request.preselectedSpace?.eventID?.let { id ->
            customEvents.events.value.firstOrNull { it.id == id }
        } ?: customEvents.activeEvent
    }

    var circleName by remember { mutableStateOf(editing?.circleName.orEmpty()) }
    var descriptionText by remember { mutableStateOf(editing?.descriptionText.orEmpty()) }
    var memo by remember { mutableStateOf(editing?.memo.orEmpty()) }
    var selectedColor by remember { mutableStateOf(editing?.color ?: WebCatalogColor.ORANGE) }
    var urlString by remember { mutableStateOf(editing?.urlString.orEmpty()) }
    var twitterURLString by remember { mutableStateOf(editing?.twitterURLString.orEmpty()) }
    var pixivURLString by remember { mutableStateOf(editing?.pixivURLString.orEmpty()) }

    var selectedMapId by remember {
        mutableStateOf(
            editing?.mapID
                ?: request.preselectedSpace?.mapID
                ?: selections.map.value?.id
                ?: event?.maps?.firstOrNull()?.id
        )
    }
    var selectedSpace by remember {
        mutableStateOf<CustomMapSpace?>(
            when {
                editing != null -> customEvents.customSpace(editing.mapID, editing.blockID, editing.spaceNumber)
                    ?: CustomMapSpace(
                        blockID = editing.blockID,
                        blockName = editing.blockName,
                        spaceNumber = editing.spaceNumber,
                        x = 0,
                        y = 0
                    )
                request.preselectedSpace != null -> {
                    val pre = request.preselectedSpace
                    customEvents.customSpace(pre.mapID, pre.blockID, pre.spaceNumber)
                        ?: CustomMapSpace(
                            blockID = pre.blockID,
                            blockName = pre.blockName,
                            spaceNumber = pre.spaceNumber,
                            x = 0,
                            y = 0
                        )
                }
                else -> null
            }
        )
    }
    var spaceSuffix by remember {
        mutableStateOf(editing?.spaceNumberSuffix ?: request.preselectedSpace?.spaceNumberSuffix ?: -1)
    }

    var cutImage by remember { mutableStateOf<Bitmap?>(editing?.let { customEvents.cutImage(it) }) }
    var didChangeCut by remember { mutableStateOf(false) }
    var didRemoveCut by remember { mutableStateOf(false) }

    var isSpacePickerShowing by remember { mutableStateOf(false) }
    var isConfirmingDelete by remember { mutableStateOf(false) }
    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<Int?>(null) }

    val selectedMap = event?.maps?.firstOrNull { it.id == selectedMapId } ?: event?.maps?.firstOrNull()
    val canSave = !isSaving && event != null && selectedMap != null && selectedSpace != null && circleName.isNotBlank()

    val cutPickerLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.GetContent()
    ) { uri ->
        if (uri != null) {
            scope.launch {
                val decoded = withContext(Dispatchers.IO) {
                    runCatching {
                        BoundedImage.decode(MAX_CUT_SIDE) { context.contentResolver.openInputStream(uri) }
                    }.getOrNull()
                }
                if (decoded != null) {
                    cutImage = decoded
                    didChangeCut = true
                    didRemoveCut = false
                }
            }
        }
    }

    ModalBottomSheet(
        onDismissRequest = { if (!isSaving) onDismiss() },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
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
                Text(
                    text = stringResource(
                        if (isEditing) R.string.custom_events_edit_circle_title
                        else R.string.custom_events_add_circle_title
                    ),
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.weight(1f)
                )
                IconButton(onClick = { if (!isSaving) onDismiss() }) {
                    Icon(
                        imageVector = Icons.Default.Close,
                        contentDescription = stringResource(R.string.close)
                    )
                }
            }

            if (event == null || event.maps.isEmpty()) {
                Text(
                    text = stringResource(R.string.custom_events_empty_hint),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(24.dp)
                )
                return@Column
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f, fill = false)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                OutlinedTextField(
                    value = circleName,
                    onValueChange = { circleName = it },
                    label = { Text(stringResource(R.string.custom_events_circle_name)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    cutImage?.let { bmp ->
                        Image(
                            bitmap = bmp.asImageBitmap(),
                            contentDescription = null,
                            contentScale = ContentScale.Crop,
                            modifier = Modifier
                                .size(64.dp)
                                .clip(RoundedCornerShape(12.dp))
                        )
                    }
                    OutlinedButton(onClick = { cutPickerLauncher.launch("image/*") }) {
                        Icon(
                            imageVector = Icons.Outlined.Image,
                            contentDescription = null,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(stringResource(R.string.custom_events_choose_cut))
                    }
                    if (cutImage != null) {
                        TextButton(onClick = {
                            cutImage = null
                            didChangeCut = false
                            didRemoveCut = true
                        }) {
                            Text(
                                text = stringResource(R.string.delete),
                                color = MaterialTheme.colorScheme.error
                            )
                        }
                    }
                }

                Surface(
                    shape = RoundedCornerShape(16.dp),
                    color = MaterialTheme.colorScheme.surfaceContainerHigh,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { isSpacePickerShowing = true }
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp, vertical = 14.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = stringResource(R.string.custom_events_space_label),
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                            Text(
                                text = selectedSpace?.let { space ->
                                    val mapPrefix = selectedMap?.hallName?.let { "$it · " }.orEmpty()
                                    "$mapPrefix${space.displayName}"
                                } ?: stringResource(R.string.custom_events_select_space),
                                style = MaterialTheme.typography.bodyLarge
                            )
                        }
                        Icon(
                            imageVector = Icons.Outlined.ChevronRight,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }

                if (selectedMap?.supportsSubspaces == true && (selectedSpace?.spaceNumber ?: 0) > 0) {
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        val options = listOf(-1 to "—", 0 to "a", 1 to "b", 2 to "c")
                        for ((value, label) in options) {
                            FilterChip(
                                selected = spaceSuffix == value,
                                onClick = { spaceSuffix = value },
                                label = { Text(label) }
                            )
                        }
                    }
                }

                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        text = stringResource(R.string.select_color),
                        style = MaterialTheme.typography.labelLarge,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    CircleColorPickerGrid(
                        selectedColor = selectedColor,
                        onColorSelected = { selectedColor = it }
                    )
                }

                OutlinedTextField(
                    value = memo,
                    onValueChange = { memo = it },
                    label = { Text(stringResource(R.string.memo)) },
                    minLines = 2,
                    modifier = Modifier.fillMaxWidth()
                )

                OutlinedTextField(
                    value = descriptionText,
                    onValueChange = { descriptionText = it },
                    label = { Text(stringResource(R.string.custom_events_description_label)) },
                    minLines = 2,
                    modifier = Modifier.fillMaxWidth()
                )

                OutlinedTextField(
                    value = urlString,
                    onValueChange = { urlString = it },
                    label = { Text(stringResource(R.string.custom_events_website_label)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                OutlinedTextField(
                    value = twitterURLString,
                    onValueChange = { twitterURLString = it },
                    label = { Text(stringResource(R.string.sns_twitter)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                OutlinedTextField(
                    value = pixivURLString,
                    onValueChange = { pixivURLString = it },
                    label = { Text(stringResource(R.string.sns_pixiv)) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                if (isEditing) {
                    TextButton(
                        onClick = { isConfirmingDelete = true },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Icon(
                            imageVector = Icons.Outlined.Delete,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.error,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = stringResource(R.string.custom_events_delete_circle),
                            color = MaterialTheme.colorScheme.error
                        )
                    }
                }
            }

            Spacer(modifier = Modifier.height(12.dp))

            errorMessage?.let {
                Text(
                    text = stringResource(it),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.error,
                    modifier = Modifier.padding(horizontal = 20.dp).padding(bottom = 12.dp)
                )
            }

            Button(
                onClick = {
                    val map = selectedMap ?: return@Button
                    val space = selectedSpace ?: return@Button
                    if (!canSave) return@Button
                    isSaving = true
                    errorMessage = null
                    scope.launch {
                        try {
                            customEvents.saveCircle(
                                eventId = event.id,
                                existingCircleId = editing?.id,
                                dayId = map.dayID,
                                mapId = map.id,
                                blockId = space.blockID,
                                blockName = space.blockName,
                                spaceNumber = space.spaceNumber,
                                spaceNumberSuffix = if (space.spaceNumber == 0) -1 else spaceSuffix,
                                circleName = circleName,
                                descriptionText = descriptionText,
                                memo = memo,
                                color = selectedColor,
                                cutImage = if (didChangeCut) cutImage else null,
                                removeExistingCut = didRemoveCut,
                                urlString = urlString,
                                twitterURLString = twitterURLString,
                                pixivURLString = pixivURLString
                            )
                            onDismiss()
                        } catch (e: CustomEventException) {
                            errorMessage = e.reason.message
                        } finally {
                            isSaving = false
                        }
                    }
                },
                enabled = canSave,
                shape = RoundedCornerShape(26.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 20.dp)
                    .height(52.dp)
            ) {
                if (isSaving) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(20.dp),
                        strokeWidth = 2.dp,
                        color = MaterialTheme.colorScheme.onPrimary
                    )
                } else {
                    Text(
                        text = stringResource(R.string.save),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }

    if (isSpacePickerShowing && event != null) {
        SpacePickerSheet(
            event = event,
            initialMapId = selectedMapId,
            selectedSpace = selectedSpace,
            onSpaceSelected = { mapId, space ->
                selectedMapId = mapId
                selectedSpace = space
            },
            onDismiss = { isSpacePickerShowing = false }
        )
    }

    if (isConfirmingDelete && editing != null && event != null) {
        AlertDialog(
            onDismissRequest = { isConfirmingDelete = false },
            title = { Text(stringResource(R.string.custom_events_delete_circle)) },
            text = { Text(stringResource(R.string.custom_events_delete_circle_message)) },
            confirmButton = {
                TextButton(onClick = {
                    isConfirmingDelete = false
                    scope.launch {
                        try {
                            customEvents.deleteCircle(event.id, editing.id)
                            onDismiss()
                        } catch (e: CustomEventException) {
                            errorMessage = e.reason.message
                        }
                    }
                }) {
                    Text(
                        text = stringResource(R.string.delete),
                        color = MaterialTheme.colorScheme.error
                    )
                }
            },
            dismissButton = {
                TextButton(onClick = { isConfirmingDelete = false }) {
                    Text(stringResource(R.string.cancel))
                }
            }
        )
    }
}
