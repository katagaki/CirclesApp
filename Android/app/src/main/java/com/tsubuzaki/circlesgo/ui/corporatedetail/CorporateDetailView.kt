package com.tsubuzaki.circlesgo.ui.corporatedetail

import android.graphics.PointF
import android.graphics.RectF
import androidx.browser.customtabs.CustomTabColorSchemeParams
import androidx.browser.customtabs.CustomTabsIntent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.outlined.PinDrop
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.core.net.toUri
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.state.CorporateState
import com.tsubuzaki.circlesgo.state.HighlightData
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.shared.FavoriteEditorDialog
import com.tsubuzaki.circlesgo.ui.shared.LocalSharedBuys
import com.tsubuzaki.circlesgo.ui.buys.BuysEditView
import com.tsubuzaki.circlesgo.ui.circledetail.CircleDetailBuysSection
import com.tsubuzaki.circlesgo.data.local.BuysCache

@Composable
fun CorporateDetailView(
    booth: CorporateBooth,
    database: CatalogDatabase,
    corporate: CorporateState,
    unifier: Unifier,
    selections: UserSelections,
    mapper: Mapper,
    eventNumber: Int,
    buysCache: BuysCache? = null,
    visibleHeight: Dp? = null
) {
    val context = LocalContext.current
    val primaryColor = MaterialTheme.colorScheme.primary.toArgb()
    val favorites by corporate.favorites.collectAsState()
    val visits by corporate.visits.collectAsState()
    val floor by corporate.floor.collectAsState()
    val favorite = remember(favorites, booth.id, eventNumber) { corporate.favorite(booth.id, eventNumber) }
    val favoriteColor = favorite?.let { item -> WebCatalogColor.entries.find { it.value == item.color } }
    val isVisited = remember(visits, booth.id, eventNumber) { corporate.isVisited(booth.id, eventNumber) }
    val links = remember(booth.id) { database.corporate.links(booth.id) }

    var isEditing by remember { mutableStateOf(false) }
    var isShowingSyncNotice by remember { mutableStateOf(false) }
    var selectedColor by remember(booth.id) { mutableStateOf(favoriteColor ?: WebCatalogColor.ORANGE) }
    var memo by remember(booth.id) { mutableStateOf(favorite?.memo.orEmpty()) }

    var isEditingBuys by remember { mutableStateOf(false) }
    var collapsesAfterEditing by remember { mutableStateOf(false) }
    if (isEditingBuys && buysCache != null) {
        BuysEditView(
            session = LocalSharedBuys.current,
            circleId = BuysCache.corporateEntryID(booth.id),
            eventNumber = eventNumber,
            buysCache = buysCache,
            circleName = booth.name,
            circleSpace = booth.boothNumber.toString(),
            onClose = {
                isEditingBuys = false
                if (collapsesAfterEditing) unifier.requestSheetCollapse()
            }
        )
        return
    }

    fun openURL(url: String) {
        CustomTabsIntent.Builder()
            .setDefaultColorSchemeParams(
                CustomTabColorSchemeParams.Builder().setToolbarColor(primaryColor).build()
            )
            .build()
            .launchUrl(context, url.toUri())
    }

    fun showOnMap() {
        val rects = floor?.layouts?.filter { it.boothID == booth.id }?.map { it.rect }.orEmpty()
        val first = rects.firstOrNull() ?: return
        val bounds = rects.drop(1).fold(RectF(first)) { acc, rect -> acc.apply { union(rect) } }
        selections.setIsCorporate(true)
        mapper.setScrollToPosition(PointF(bounds.centerX(), bounds.centerY()))
        mapper.setHighlightData(HighlightData(sourceRect = bounds, shouldBlink = true))
        unifier.requestSheetCollapse()
    }

    Column(
        modifier = if (visibleHeight != null) {
            Modifier.fillMaxWidth().wrapContentHeight(Alignment.Top).height(visibleHeight)
        } else {
            Modifier.fillMaxSize()
        }
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            IconButton(onClick = { unifier.popSheetPath() }) {
                Icon(
                    imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                    contentDescription = stringResource(R.string.back)
                )
            }
            Text(
                text = booth.name,
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f)
            )
            IconButton(onClick = { showOnMap() }) {
                Icon(
                    imageVector = Icons.Outlined.PinDrop,
                    contentDescription = stringResource(R.string.show_on_map),
                    tint = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            CorporateDetailHero(
                booth = booth,
                database = database.corporate,
                favoriteColor = favoriteColor,
                isVisited = isVisited,
                modifier = Modifier.padding(top = 8.dp)
            )
            if (isVisited) {
                FilledTonalButton(
                    onClick = { corporate.setVisited(booth.id, eventNumber, false) },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Icon(Icons.Filled.Check, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(stringResource(R.string.mark_not_visited))
                }
            } else {
                OutlinedButton(
                    onClick = { corporate.setVisited(booth.id, eventNumber, true) },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(stringResource(R.string.mark_visited))
                }
            }
            favorite?.memo?.takeIf { it.isNotBlank() }?.let {
                Text(
                    text = it,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            if (booth.summary.isNotBlank()) {
                HorizontalDivider()
                CorporateDetailSection(stringResource(R.string.corporate_about), booth.summary)
            }
            if (booth.products.isNotBlank()) {
                HorizontalDivider()
                CorporateDetailSection(stringResource(R.string.corporate_products), booth.products)
            }
            if (buysCache != null) {
                HorizontalDivider()
                CircleDetailBuysSection(
                    circleID = BuysCache.corporateEntryID(booth.id),
                    eventNumber = eventNumber,
                    buysCache = buysCache,
                    onEdit = {
                        collapsesAfterEditing = visibleHeight != null
                        isEditingBuys = true
                        unifier.requestSheetExpand()
                    }
                )
            }
            Spacer(modifier = Modifier.height(24.dp))
        }

        CorporateDetailToolbar(
            favoriteColor = favoriteColor,
            links = links,
            onFavorite = {
                selectedColor = favoriteColor ?: WebCatalogColor.ORANGE
                memo = favorite?.memo.orEmpty()
                if (favorite == null && !corporate.hasSeenSyncNotice) {
                    isShowingSyncNotice = true
                } else {
                    isEditing = true
                }
            },
            onOpenURL = { openURL(it) }
        )
    }

    if (isShowingSyncNotice) {
        AlertDialog(
            onDismissRequest = {
                corporate.markSyncNoticeSeen()
                isShowingSyncNotice = false
                isEditing = true
            },
            title = { Text(stringResource(R.string.corporate_favorite_sync_title)) },
            text = { Text(stringResource(R.string.corporate_favorite_sync_message)) },
            confirmButton = {
                TextButton(onClick = {
                    corporate.markSyncNoticeSeen()
                    isShowingSyncNotice = false
                    isEditing = true
                }) {
                    Text(stringResource(R.string.ok))
                }
            }
        )
    }

    if (isEditing) {
        FavoriteEditorDialog(
            isFavorited = favorite != null,
            selectedColor = selectedColor,
            onColorSelected = { selectedColor = it },
            memo = memo,
            onMemoChange = { memo = it },
            isSaving = false,
            onSave = {
                corporate.setFavorite(booth.id, eventNumber, selectedColor, memo)
                isEditing = false
            },
            onRemove = {
                corporate.removeFavorite(booth.id, eventNumber)
                isEditing = false
            },
            onDismiss = { isEditing = false }
        )
    }
}
