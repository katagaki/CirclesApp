package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.DataFetcher
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuyStatus
import com.tsubuzaki.circlesgo.state.CatalogCache
import com.tsubuzaki.circlesgo.state.CircleDisplayMode
import com.tsubuzaki.circlesgo.state.ComiketHall
import com.tsubuzaki.circlesgo.state.Events
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.state.VisitsState
import com.tsubuzaki.circlesgo.ui.catalog.CircleGrid
import com.tsubuzaki.circlesgo.ui.catalog.CircleList
import com.tsubuzaki.circlesgo.ui.route.RouteOnboardingView
import com.tsubuzaki.circlesgo.ui.route.RouteSafetyAlert
import com.tsubuzaki.circlesgo.ui.shared.LocalSharedBuys
import com.tsubuzaki.circlesgo.ui.shared.LocalCorporate
import com.tsubuzaki.circlesgo.ui.unified.UnifiedRouteNoStopsCard
import com.tsubuzaki.circlesgo.wayfinding.RouteDestination
import com.tsubuzaki.circlesgo.wayfinding.RoutePoint
import com.tsubuzaki.circlesgo.wayfinding.RouteRequest
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import androidx.compose.runtime.rememberCoroutineScope

@Composable
fun NaviView(
    navigator: Navigator,
    database: CatalogDatabase,
    selections: UserSelections,
    favorites: FavoritesState,
    mapper: Mapper,
    unifier: Unifier,
    events: Events,
    buysCache: BuysCache,
    visitsState: VisitsState
) {
    val scope = rememberCoroutineScope()
    val selectedMap by selections.map.collectAsState()
    val selectedDate by selections.date.collectAsState()
    val layouts by mapper.layouts.collectAsState()
    val favoriteItems by favorites.wcIDMappedItems.collectAsState()
    val visits by visitsState.visits.collectAsState()
    val buysVersion by buysCache.version.collectAsState()
    val displayMode by selections.displayMode.collectAsState()
    val gridSize by selections.gridSize.collectAsState()
    val listSize by selections.listSize.collectAsState()
    val sharedBuys = LocalSharedBuys.current?.takeIf { it.isActive }
    val isCorporate by selections.isCorporate.collectAsState()
    val corporate = LocalCorporate.current
    val corporateFloor = corporate?.floor?.collectAsState()?.value
    val corporateBooths = corporate?.booths?.collectAsState()?.value.orEmpty()
    val corporateFavorites = corporate?.favorites?.collectAsState()?.value
    val corporateVisits = corporate?.visits?.collectAsState()?.value
    val isCorporateGuide = isCorporate && corporate != null && corporateFloor != null

    var searchTerm by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<ComiketCircle>?>(null) }
    var isOnboardingPresented by remember { mutableStateOf(false) }
    var pendingMode by remember { mutableStateOf<Navigator.Mode?>(null) }
    var pendingGo by remember { mutableStateOf<(() -> Unit)?>(null) }
    var ownBuysOnMap by remember { mutableStateOf<List<Int>>(emptyList()) }
    var sharedBuysOnMap by remember { mutableStateOf<List<Int>>(emptyList()) }

    val isMapReady = if (isCorporate) corporateFloor != null else selectedMap != null && selectedDate != null
    val eventNumber = events.displayedEventNumber

    fun favoriteColors(): Map<Int, WebCatalogColor> =
        if (isCorporateGuide) {
            corporate!!.favoriteColors(eventNumber)
        } else {
            favoriteItems.orEmpty().mapValues { WebCatalogColor.fromValue(it.value.favorite.color) }
        }

    fun startRoute(
        colors: Map<Int, WebCatalogColor>,
        colorPriority: List<WebCatalogColor>?,
        includesVisited: Boolean,
        origin: RoutePoint? = null
    ) {
        if (isCorporateGuide) {
            navigator.start(
                Navigator.GuideContext(
                    eventNumber = eventNumber,
                    mapID = Navigator.CORPORATE_MAP_ID,
                    mapName = "",
                    hall = null,
                    day = Navigator.CORPORATE_MAP_ID,
                    layouts = emptyMap(),
                    favoriteColors = colors,
                    visitedCircleIDs = if (includesVisited) emptyList() else {
                        corporate!!.visitedBoothIDs(eventNumber).toList()
                    },
                    colorPriority = colorPriority,
                    corporateFloor = corporateFloor,
                    corporateBooths = corporateBooths
                ),
                origin
            )
            return
        }
        val map = selectedMap ?: return
        val date = selectedDate ?: return
        val hall = ComiketHall.fromValue(map.filename) ?: return
        navigator.start(
            Navigator.GuideContext(
                eventNumber = eventNumber,
                mapID = map.id,
                mapName = map.name,
                hall = hall,
                day = date.id,
                layouts = mapper.layouts.value,
                favoriteColors = colors,
                visitedCircleIDs = if (includesVisited) emptyList() else visits
                    .filter { it.eventNumber == eventNumber }
                    .map { it.circleID },
                colorPriority = colorPriority
            ),
            origin
        )
    }

    fun routeThrough(webCatalogIDs: List<Int>) {
        if (webCatalogIDs.isEmpty()) return
        val colors = favoriteColors()
        startRoute(webCatalogIDs.associateWith { colors[it] ?: WebCatalogColor.UNCOLORED }, null, true)
    }

    /** How many favourites of each colour sit on the open map. */
    fun colorCounts(): Map<WebCatalogColor, Int> {
        val colors = favoriteColors()
        if (isCorporateGuide) return colors.values.groupingBy { it }.eachCount()
        val counts = mutableMapOf<WebCatalogColor, Int>()
        for (webCatalogIDs in layouts.values) {
            for (webCatalogID in webCatalogIDs) {
                colors[webCatalogID]?.let { counts[it] = (counts[it] ?: 0) + 1 }
            }
        }
        return counts
    }

    fun proceed(mode: Navigator.Mode) {
        when (mode) {
            Navigator.Mode.EFFICIENT -> startRoute(favoriteColors(), null, false)
            Navigator.Mode.PRIORITIZED -> navigator.openPriority(colorCounts()) { priority ->
                startRoute(favoriteColors(), priority, false)
            }
        }
    }

    fun go(action: () -> Unit) {
        if (navigator.hidesSafetyAlert) action() else pendingGo = action
    }

    fun continueGo() {
        val action = pendingGo
        pendingGo = null
        action?.invoke()
    }

    fun choose(mode: Navigator.Mode) {
        pendingMode = mode
        if (navigator.hasSeenOnboarding) {
            pendingMode = null
            proceed(mode)
        } else {
            isOnboardingPresented = true
        }
    }

    fun isShowing(destination: RouteDestination): Boolean = when (destination) {
        is RouteDestination.Circle -> {
            val webCatalogID = destination.circle.extendedInformation?.webCatalogID
            val map = selectedMap
            val date = selectedDate
            !isCorporate && map != null && date != null && date.id == destination.circle.day &&
                navigator.openMapKey == Navigator.mapKey(map.id, date.id) &&
                layouts.values.any { webCatalogID in it }
        }
        is RouteDestination.Booth ->
            isCorporateGuide && navigator.openMapKey == Navigator.corporateMapKey(eventNumber)
    }

    fun routeDirectly(request: RouteRequest) {
        val id = when (val destination = request.destination) {
            is RouteDestination.Circle -> destination.circle.extendedInformation?.webCatalogID ?: return
            is RouteDestination.Booth -> destination.booth.id
        }
        val color = favoriteColors()[id] ?: WebCatalogColor.UNCOLORED
        startRoute(mapOf(id to color), null, true, request.origin)
    }

    fun startDirections(request: RouteRequest) {
        searchTerm = ""
        results = null
        navigator.pendingDirections = null
        if (isShowing(request.destination)) {
            routeDirectly(request)
            return
        }
        navigator.pendingDirections = request
        when (val destination = request.destination) {
            is RouteDestination.Circle -> scope.launch {
                val circle = destination.circle
                val fetcher = DataFetcher(database.getTextDatabase())
                val mapID = fetcher.mapID(circle.blockID)
                val map = withContext(Dispatchers.IO) { database.maps().firstOrNull { it.id == mapID } }
                val date = withContext(Dispatchers.IO) { database.dates().firstOrNull { it.id == circle.day } }
                if (navigator.pendingDirections != request) return@launch
                if (map == null || date == null) {
                    navigator.pendingDirections = null
                    return@launch
                }
                selections.setMap(map)
                selections.setDate(date)
            }
            is RouteDestination.Booth -> selections.setIsCorporate(true)
        }
    }

    LaunchedEffect(navigator.requestedDirections) {
        val request = navigator.requestedDirections ?: return@LaunchedEffect
        navigator.clearRequestedDirections()
        go { startDirections(request) }
    }

    LaunchedEffect(navigator.pendingDirections, navigator.openMapKey, layouts, isCorporateGuide) {
        val request = navigator.pendingDirections ?: return@LaunchedEffect
        if (!isShowing(request.destination)) return@LaunchedEffect
        navigator.pendingDirections = null
        routeDirectly(request)
    }

    LaunchedEffect(navigator.isActive) {
        if (navigator.isActive) {
            searchTerm = ""
            results = null
        }
    }

    LaunchedEffect(searchTerm) {
        if (searchTerm.isEmpty()) {
            results = null
            return@LaunchedEffect
        }
        delay(250)
        results = withContext(Dispatchers.IO) {
            CatalogCache.searchCircles(searchTerm, database)?.let { database.circles(it.take(100)) }
        }
    }

    val sharedItems = sharedBuys?.items
    LaunchedEffect(layouts, buysVersion, eventNumber, sharedItems, isCorporateGuide, corporateBooths) {
        if (isCorporateGuide) {
            val boothIDs = corporateBooths.map { it.id }.toSet()
            ownBuysOnMap = withContext(Dispatchers.IO) {
                buysCache.entries(eventNumber)
                    .filter { entry ->
                        entry.items.any { it.status == BuysCache.STATUS_PENDING && it.name.isNotBlank() }
                    }
                    .mapNotNull { BuysCache.corporateBoothID(it.circleID) }
                    .filter { it in boothIDs }
            }
            sharedBuysOnMap = emptyList()
            return@LaunchedEffect
        }
        val onMap = layouts.values.flatten().toSet()
        val fetcher = DataFetcher(database.getTextDatabase())
        suspend fun onMapIDs(circleIDs: List<Int>): List<Int> =
            if (circleIDs.isEmpty()) emptyList() else fetcher.webCatalogIDs(circleIDs).filter { it in onMap }
        val ownCircleIDs = withContext(Dispatchers.IO) {
            buysCache.entries(eventNumber)
                .filter { entry ->
                    entry.items.any { it.status == BuysCache.STATUS_PENDING && it.name.isNotBlank() }
                }
                .map { it.circleID }
        }
        ownBuysOnMap = onMapIDs(ownCircleIDs)
        sharedBuysOnMap = if (sharedBuys != null && sharedItems != null) {
            onMapIDs(
                sharedItems
                    .filter {
                        it.status == SharedBuyStatus.PENDING &&
                            (it.assignee == null || it.assignee == sharedBuys.actorPid)
                    }
                    .map { it.circleId }
                    .distinct()
            )
        } else {
            emptyList()
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        if (navigator.isActive) {
            NaviActiveRoute(
                navigator, database, favorites, selections, unifier, buysCache, eventNumber,
                modifier = Modifier.weight(1f)
            )
            NaviStepToolbar(navigator)
            return@Column
        }
        if (!isCorporate) NaviSearchField(searchTerm) { searchTerm = it }
        val currentResults = results
        if (currentResults != null) {
            if (currentResults.isEmpty()) {
                Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    Text(
                        stringResource(R.string.navi_no_results),
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            } else if (displayMode == CircleDisplayMode.GRID) {
                CircleGrid(
                    circles = currentResults,
                    displayMode = gridSize,
                    database = database,
                    favorites = favorites,
                    onSelect = { startDirections(RouteRequest(RouteDestination.Circle(it))) }
                )
            } else {
                CircleList(
                    circles = currentResults,
                    displayMode = listSize,
                    database = database,
                    favorites = favorites,
                    onSelect = { startDirections(RouteRequest(RouteDestination.Circle(it))) }
                )
            }
            return@Column
        }
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            if (navigator.isNoStopsAlertPresented) {
                UnifiedRouteNoStopsCard { navigator.dismissNoStops() }
            }
            NaviModesSection(
                isEnabled = isMapReady,
                ownBuysCount = ownBuysOnMap.size,
                sharedBuysCount = if (sharedBuys != null && !isCorporateGuide) sharedBuysOnMap.size else null,
                onChoose = { mode -> go { choose(mode) } },
                onOwnBuys = { go { routeThrough(ownBuysOnMap) } },
                onSharedBuys = { go { routeThrough(sharedBuysOnMap) } }
            )
            TextButton(
                onClick = {
                    pendingMode = null
                    isOnboardingPresented = true
                },
                modifier = Modifier.align(Alignment.CenterHorizontally)
            ) {
                Icon(Icons.AutoMirrored.Filled.HelpOutline, contentDescription = null)
                Text(stringResource(R.string.route_onboarding_open), modifier = Modifier.padding(start = 8.dp))
            }
        }
    }

    if (pendingGo != null) {
        RouteSafetyAlert(
            onGotIt = { continueGo() },
            onDontShowAgain = {
                navigator.setHidesSafetyAlert()
                continueGo()
            },
            onDismiss = { pendingGo = null }
        )
    }

    if (isOnboardingPresented) {
        RouteOnboardingView(navigator) {
            isOnboardingPresented = false
            val mode = pendingMode
            pendingMode = null
            if (navigator.hasSeenOnboarding && mode != null) proceed(mode)
        }
    }
}
