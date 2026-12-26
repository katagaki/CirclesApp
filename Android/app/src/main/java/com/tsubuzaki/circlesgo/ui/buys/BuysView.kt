package com.tsubuzaki.circlesgo.ui.buys

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.HelpOutline
import androidx.compose.material.icons.outlined.ShoppingBag
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.Events
import androidx.compose.material3.PrimaryTabRow
import androidx.compose.material3.Tab
import com.tsubuzaki.circlesgo.ui.shared.LocalSharedBuys
import com.tsubuzaki.circlesgo.ui.shared.LocalCorporate
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.ui.sharedbuys.SharedBuysList
import com.tsubuzaki.circlesgo.ui.sharedbuys.SharedBuysSheet
import com.tsubuzaki.circlesgo.state.BuysState
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
fun BuysView(
    database: CatalogDatabase,
    buysCache: BuysCache,
    events: Events,
    selections: UserSelections,
    unifier: Unifier,
    buysState: BuysState = remember { BuysState() }
) {
    val sharedBuys = LocalSharedBuys.current
    var scope by rememberSaveable { mutableStateOf(0) }
    var hasChosenScope by rememberSaveable { mutableStateOf(false) }
    var isShowingSharedSheet by remember { mutableStateOf(false) }

    val buysVersion by buysCache.version.collectAsState()
    val selectedDate by selections.date.collectAsState()
    val eventNumber = events.displayedEventNumber

    val entries by buysState.entries.collectAsState()
    val circlesByID by buysState.circlesByID.collectAsState()
    val hasSeenOnboarding by selections.hasSeenBuysOnboarding.collectAsState()
    var isOnboardingPresented by remember { mutableStateOf(!selections.hasSeenBuysOnboarding.value) }

    val sharedCircleIDs = sharedBuys?.items?.map { it.circleId }?.distinct().orEmpty()
    val corporateBooths = LocalCorporate.current?.booths?.collectAsState()?.value.orEmpty()
    val boothsByID = remember(corporateBooths) { corporateBooths.associateBy { it.id } }

    LaunchedEffect(buysVersion, eventNumber, sharedCircleIDs) {
        withContext(Dispatchers.IO) {
            val loaded = buysCache.entries(eventNumber)
                .filter { entry -> entry.items.any { it.name.isNotBlank() } }
            val circles = database.circles((loaded.map { it.circleID } + sharedCircleIDs).filter { it > 0 }.distinct())
            buysState.update(loaded, circles.associateBy { it.id })
        }
    }

    val visibleEntries = selectedDate?.let { date ->
        entries.filter { it.circleID < 0 || circlesByID[it.circleID]?.day == date.id }
    } ?: entries

    fun cost(of: List<BuysCache.BuyEntry>): Int {
        return of.sumOf { entry ->
            entry.items
                .filter { it.name.isNotBlank() && it.status != BuysCache.STATUS_CANCELLED }
                .sumOf { it.cost }
        }
    }

    val totalCost = cost(visibleEntries)
    val grandTotalCost = cost(entries)

    LaunchedEffect(sharedBuys?.isActive) {
        if (sharedBuys?.isActive == true && !hasChosenScope) scope = 1
    }

    if (isShowingSharedSheet && sharedBuys != null) {
        SharedBuysSheet(sharedBuys) { isShowingSharedSheet = false }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        Surface(color = MaterialTheme.colorScheme.surface) {
            Column {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(
                        onClick = { isOnboardingPresented = true },
                        modifier = Modifier.padding(horizontal = 4.dp)
                    ) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Outlined.HelpOutline,
                            contentDescription = stringResource(R.string.buys_onboarding_open),
                            tint = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    if (sharedBuys != null) {
                        PrimaryTabRow(
                            selectedTabIndex = scope,
                            modifier = Modifier.weight(1f),
                            containerColor = Color.Transparent,
                            divider = {}
                        ) {
                            Tab(
                                selected = scope == 0,
                                onClick = { scope = 0; hasChosenScope = true },
                                text = { Text(stringResource(R.string.buys_scope_mine)) }
                            )
                            Tab(
                                selected = scope == 1,
                                onClick = { scope = 1; hasChosenScope = true },
                                text = { Text(stringResource(R.string.buys_scope_shared)) }
                            )
                        }
                        // Balances the help button so the tabs stay centered
                        Spacer(modifier = Modifier.width(56.dp))
                    } else {
                        Spacer(modifier = Modifier.weight(1f))
                    }
                }
                HorizontalDivider(color = MaterialTheme.colorScheme.surfaceVariant)
            }
        }

        if (sharedBuys != null && scope == 1) {
            SharedBuysList(
                session = sharedBuys,
                circlesByID = circlesByID,
                onCircleTapped = { unifier.showCircleDetail(it) },
                onOpenSession = { isShowingSharedSheet = true },
                onStart = {
                    sharedBuys.adoptIdentity()
                    sharedBuys.start(eventNumber, sharedBuys.nickname)
                    isShowingSharedSheet = true
                }
            )
        } else if (visibleEntries.isEmpty()) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(16.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center
            ) {
                Icon(
                    imageVector = Icons.Outlined.ShoppingBag,
                    contentDescription = null,
                    modifier = Modifier.size(48.dp),
                    tint = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(modifier = Modifier.height(8.dp))
                Text(
                    text = stringResource(
                        if (entries.isEmpty()) R.string.buys_no_buys
                        else R.string.buys_no_buys_on_day
                    ),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold
                )
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = stringResource(
                        if (entries.isEmpty()) R.string.buys_no_buys_description
                        else R.string.buys_no_buys_on_day_description
                    ),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                if (entries.isNotEmpty()) {
                    Spacer(modifier = Modifier.height(16.dp))
                    TotalRow(
                        label = stringResource(R.string.buys_grand_total),
                        cost = grandTotalCost,
                        emphasized = true
                    )
                }
            }
        } else {
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = androidx.compose.foundation.layout.PaddingValues(
                    horizontal = 16.dp,
                    vertical = 8.dp
                ),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                items(visibleEntries, key = { it.circleID }) { entry ->
                    val circle = circlesByID[entry.circleID]
                    val booth = BuysCache.corporateBoothID(entry.circleID)?.let { boothsByID[it] }
                    BuysEntryCard(
                        entry = entry,
                        circle = circle,
                        booth = booth,
                        buysCache = buysCache,
                        onItemTapped = { item ->
                            buysCache.updateItem(
                                circleID = entry.circleID,
                                eventNumber = eventNumber,
                                item = item.copy(status = BuysCache.nextStatus(item.status))
                            )
                        },
                        onCircleTapped = {
                            when {
                                booth != null -> unifier.showCorporateDetail(booth)
                                circle != null -> unifier.showCircleDetail(circle)
                            }
                        }
                    )
                }
                item {
                    Surface(
                        shape = RoundedCornerShape(12.dp),
                        color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f)
                    ) {
                        Column(modifier = Modifier.padding(16.dp)) {
                            TotalRow(
                                label = stringResource(R.string.buys_total),
                                cost = totalCost,
                                emphasized = true
                            )
                            if (selectedDate != null) {
                                Spacer(modifier = Modifier.height(4.dp))
                                TotalRow(
                                    label = stringResource(R.string.buys_grand_total),
                                    cost = grandTotalCost,
                                    emphasized = false
                                )
                            }
                        }
                    }
                    Spacer(modifier = Modifier.height(24.dp))
                }
            }
        }
    }

    if (isOnboardingPresented) {
        BuysOnboardingSheet(
            hasSeenOnboarding = hasSeenOnboarding,
            onStart = { selections.setHasSeenBuysOnboarding(true) },
            onDismiss = { isOnboardingPresented = false }
        )
    }
}

@Composable
private fun TotalRow(label: String, cost: Int, emphasized: Boolean) {
    Row(modifier = Modifier.fillMaxWidth()) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            fontWeight = if (emphasized) FontWeight.Bold else FontWeight.Normal,
            color = if (emphasized) MaterialTheme.colorScheme.onSurface
            else MaterialTheme.colorScheme.onSurfaceVariant
        )
        Spacer(modifier = Modifier.weight(1f))
        Text(
            text = stringResource(R.string.buys_cost_value, cost),
            style = MaterialTheme.typography.bodyMedium,
            fontWeight = if (emphasized) FontWeight.Bold else FontWeight.Normal,
            fontFamily = FontFamily.Monospace,
            color = if (emphasized) MaterialTheme.colorScheme.onSurface
            else MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}

@Composable
private fun BuysEntryCard(
    entry: BuysCache.BuyEntry,
    circle: ComiketCircle?,
    booth: CorporateBooth?,
    buysCache: BuysCache,
    onItemTapped: (BuysCache.BuyItem) -> Unit,
    onCircleTapped: () -> Unit
) {
    Surface(
        shape = RoundedCornerShape(12.dp),
        color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f)
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable(enabled = circle != null || booth != null) { onCircleTapped() },
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = booth?.name ?: circle?.circleName ?: "#${entry.circleID}",
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    booth?.let {
                        Text(
                            text = stringResource(R.string.corporate) + " · " + it.boothNumber,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    circle?.spaceName()?.let { space ->
                        Text(
                            text = stringResource(R.string.day_format, circle.day) + " · " + space,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }
            HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))
            BuyItemGrid(entry.items.filter { it.name.isNotBlank() }.sortedBy { it.sortOrder }) { item ->
                BuyItemTile(
                    name = item.name,
                    cost = item.cost,
                    photo = buysCache.image(item.id),
                    status = item.status,
                    onTap = { onItemTapped(item) }
                )
            }
        }
    }
}
