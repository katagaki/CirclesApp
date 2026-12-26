package com.tsubuzaki.circlesgo.ui.customevents

import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.CustomMapSpace
import java.text.Normalizer

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SpacePickerSheet(
    event: CustomEvent,
    initialMapId: Int?,
    selectedSpace: CustomMapSpace?,
    onSpaceSelected: (mapId: Int, space: CustomMapSpace) -> Unit,
    onDismiss: () -> Unit
) {
    var activeMapId by remember { mutableStateOf(initialMapId ?: event.maps.firstOrNull()?.id) }
    var searchText by remember { mutableStateOf("") }
    var manualBlock by remember { mutableStateOf(selectedSpace?.blockName.orEmpty()) }
    var manualNumber by remember {
        mutableStateOf(selectedSpace?.spaceNumber?.takeIf { it > 0 }?.toString().orEmpty())
    }

    val selectedMap = event.maps.firstOrNull { it.id == activeMapId } ?: event.maps.firstOrNull()
    val namedTitle = stringResource(R.string.custom_events_space_picker_named)

    val groupedSpaces = remember(selectedMap, searchText, namedTitle) {
        val spaces = selectedMap?.spaces.orEmpty()
        val query = searchText.trim()
        val filtered = if (query.isEmpty()) {
            spaces
        } else {
            val normalizedQuery = normalizeSearchText(query)
            spaces.filter { space ->
                normalizeSearchText(space.displayName).contains(normalizedQuery) ||
                    normalizeSearchText("${space.blockName}${space.spaceNumber}").contains(normalizedQuery) ||
                    normalizeSearchText(space.blockName).contains(normalizedQuery) ||
                    normalizeSearchText(space.name.orEmpty()).contains(normalizedQuery) ||
                    space.spaceNumber.toString().contains(normalizedQuery)
            }
        }
        val named = filtered.filter { it.spaceNumber == 0 }.sortedBy { it.blockName }
        val blocks = filtered.filter { it.spaceNumber != 0 }
            .groupBy { it.blockName }
            .entries
            .sortedWith(compareBy<Map.Entry<String, List<CustomMapSpace>>> { it.key == "?" }.thenBy { it.key })
            .map { it.key to it.value.sortedBy { s -> s.spaceNumber } }
        buildList {
            if (named.isNotEmpty()) add(namedTitle to named)
            addAll(blocks)
        }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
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
                    text = stringResource(R.string.custom_events_space_picker_title),
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.weight(1f)
                )
                IconButton(onClick = onDismiss) {
                    Icon(
                        imageVector = Icons.Default.Close,
                        contentDescription = stringResource(R.string.close)
                    )
                }
            }

            if (event.maps.size > 1) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState())
                        .padding(horizontal = 20.dp, vertical = 4.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    for (map in event.maps) {
                        FilterChip(
                            selected = map.id == selectedMap?.id,
                            onClick = { activeMapId = map.id },
                            label = { Text(map.hallName) }
                        )
                    }
                }
            }

            if (selectedMap != null && selectedMap.spaces.isNotEmpty()) {
                OutlinedTextField(
                    value = searchText,
                    onValueChange = { searchText = it },
                    placeholder = { Text(stringResource(R.string.custom_events_space_picker_search)) },
                    leadingIcon = { Icon(Icons.Outlined.Search, contentDescription = null) },
                    singleLine = true,
                    shape = RoundedCornerShape(24.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 20.dp, vertical = 8.dp)
                )

                LazyColumn(
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(max = 420.dp)
                        .padding(bottom = 16.dp)
                ) {
                    groupedSpaces.forEach { (blockName, spaces) ->
                        item(key = "header-$blockName") {
                            Text(
                                text = blockName,
                                style = MaterialTheme.typography.labelLarge,
                                color = MaterialTheme.colorScheme.primary,
                                modifier = Modifier.padding(horizontal = 24.dp, vertical = 8.dp)
                            )
                        }
                        items(spaces, key = { it.id }) { space ->
                            val isSelected = selectedSpace?.id == space.id
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable {
                                        onSpaceSelected(selectedMap.id, space)
                                        onDismiss()
                                    }
                                    .padding(horizontal = 24.dp, vertical = 12.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = space.displayName,
                                        style = MaterialTheme.typography.bodyLarge
                                    )
                                    space.subtitle?.let { sub ->
                                        Text(
                                            text = sub,
                                            style = MaterialTheme.typography.bodySmall,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                }
                                if (isSelected) {
                                    Icon(
                                        imageVector = Icons.Default.Check,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.primary
                                    )
                                }
                            }
                            HorizontalDivider(
                                modifier = Modifier.padding(horizontal = 24.dp),
                                color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f)
                            )
                        }
                    }
                }
            } else if (selectedMap != null) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 20.dp, vertical = 12.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Text(
                        text = stringResource(R.string.custom_events_space_picker_manual_hint),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Row(modifier = Modifier.fillMaxWidth()) {
                        OutlinedTextField(
                            value = manualBlock,
                            onValueChange = { manualBlock = it },
                            label = { Text(stringResource(R.string.custom_events_block_label)) },
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        Spacer(modifier = Modifier.width(12.dp))
                        OutlinedTextField(
                            value = manualNumber,
                            onValueChange = { input -> manualNumber = input.filter { it.isDigit() } },
                            label = { Text(stringResource(R.string.custom_events_space_number_label)) },
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Spacer(modifier = Modifier.height(4.dp))
                    Button(
                        onClick = {
                            val block = manualBlock.trim().ifEmpty { "?" }
                            val num = manualNumber.toIntOrNull() ?: 0
                            val existingBlockId = event.maps
                                .flatMap { it.spaces }
                                .firstOrNull { it.blockName == block }?.blockID
                                ?: event.circles.firstOrNull { it.blockName == block }?.blockID
                                ?: event.nextBlockID
                            val space = CustomMapSpace(
                                blockID = existingBlockId,
                                blockName = block,
                                spaceNumber = num,
                                x = selectedMap.imageWidth / 2,
                                y = selectedMap.imageHeight / 2
                            )
                            onSpaceSelected(selectedMap.id, space)
                            onDismiss()
                        },
                        enabled = manualBlock.isNotBlank() || manualNumber.isNotBlank(),
                        shape = RoundedCornerShape(24.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(48.dp)
                    ) {
                        Text(text = stringResource(R.string.custom_events_space_picker_use_space))
                    }
                    Spacer(modifier = Modifier.height(8.dp))
                }
            }
        }
    }
}

private fun normalizeSearchText(text: String): String {
    val nfkc = Normalizer.normalize(text, Normalizer.Form.NFKC).lowercase()
    val sb = StringBuilder(nfkc.length)
    for (ch in nfkc) {
        // Convert katakana to hiragana for Japanese block search parity with iOS
        if (ch in '\u30A1'..'\u30F6') {
            sb.append((ch.code - 0x60).toChar())
        } else {
            sb.append(ch)
        }
    }
    return sb.toString()
}
