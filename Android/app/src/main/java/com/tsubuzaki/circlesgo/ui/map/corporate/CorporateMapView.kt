package com.tsubuzaki.circlesgo.ui.map.corporate

import android.graphics.Bitmap
import android.graphics.PointF
import android.graphics.RectF
import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.CorporateState
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.map.MapGestureLayer
import com.tsubuzaki.circlesgo.ui.map.MapHighlightLayer
import com.tsubuzaki.circlesgo.ui.map.MapImageLayer
import com.tsubuzaki.circlesgo.ui.map.MapRouteHoldLayer
import com.tsubuzaki.circlesgo.ui.map.MapRouteLayer
import com.tsubuzaki.circlesgo.ui.shared.LocalNavigator
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
fun CorporateMapView(
    database: CatalogDatabase,
    corporate: CorporateState,
    mapper: Mapper,
    selections: UserSelections,
    unifier: Unifier,
    eventNumber: Int,
    topInset: Dp = 0.dp
) {
    val floor by corporate.floor.collectAsState()
    val booths by corporate.booths.collectAsState()
    val favorites by corporate.favorites.collectAsState()
    val visits by corporate.visits.collectAsState()
    val canvasWidth by mapper.canvasWidth.collectAsState()
    val canvasHeight by mapper.canvasHeight.collectAsState()
    val scrollToPosition by mapper.scrollToPosition.collectAsState()
    val persistedZoom by selections.mapZoomLevel.collectAsState()
    val darkenMapInDarkMode by selections.darkenMapInDarkMode.collectAsState()
    val navigator = LocalNavigator.current

    var mapImage by remember { mutableStateOf<Bitmap?>(null) }
    var zoomScale by remember { mutableFloatStateOf(persistedZoom) }
    val layouts = floor?.layouts.orEmpty()
    val boothsByID = remember(booths) { booths.associateBy { it.id } }
    val favoriteColors = remember(favorites, eventNumber) { corporate.favoriteColors(eventNumber) }
    val visitedBoothIDs = remember(visits, eventNumber) { corporate.visitedBoothIDs(eventNumber) }

    LaunchedEffect(floor, booths) {
        mapper.setPopoverData(null)
        val currentFloor = floor ?: run {
            mapImage = null
            return@LaunchedEffect
        }
        val image = withContext(Dispatchers.IO) { database.corporate.mapImage(currentFloor.map.area) }
        image?.let { mapper.setCanvasSize(it.width.dp, it.height.dp) }
        mapImage = image
        val first = currentFloor.layouts.firstOrNull()?.rect
        if (first != null && mapper.scrollToPosition.value == null) {
            val bounds = currentFloor.layouts.drop(1).fold(RectF(first)) { acc, layout ->
                acc.apply { union(layout.rect) }
            }
            mapper.setScrollToPosition(PointF(bounds.centerX(), bounds.centerY()))
        }
        navigator?.enterMap(Navigator.corporateMapKey(eventNumber))
        navigator?.loadCorporateMap(eventNumber, currentFloor, booths)
        navigator?.resumeCorporate(eventNumber, currentFloor, booths)
    }

    val currentStep = navigator?.currentStep
    LaunchedEffect(currentStep) {
        val path = currentStep?.path ?: return@LaunchedEffect
        val first = path.firstOrNull() ?: return@LaunchedEffect
        val last = path.last()
        mapper.setScrollToPosition(
            PointF(((first.x + last.x) / 2.0).toFloat(), ((first.y + last.y) / 2.0).toFloat())
        )
    }

    val image = mapImage
    if (image == null) {
        Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            CircularProgressIndicator()
        }
        return
    }

    Box(
        modifier = Modifier
            .background(if (isSystemInDarkTheme()) Color.Black else Color.White)
            .fillMaxSize()
    ) {
        MapGestureLayer(
            layouts = emptyMap(),
            spaceSize = SPACE_SIZE,
            canvasWidth = canvasWidth,
            canvasHeight = canvasHeight,
            popoverData = null,
            mapper = mapper,
            zoomScale = zoomScale,
            onZoomChange = {
                zoomScale = it
                selections.setMapZoomLevel(it)
            },
            scrollToPosition = scrollToPosition,
            onScrollCompleted = { mapper.clearScrollToPosition() },
            topInset = topInset,
            onLongPress = { x, y ->
                if (navigator != null && (navigator.isActive || favoriteColors.isNotEmpty())) {
                    navigator.hold(x, y, SPACE_SIZE)
                }
            },
            onTapIntercept = { x, y ->
                if (navigator != null) {
                    if (navigator.selectClosure(x, y, SPACE_SIZE)) return@MapGestureLayer true
                    if (navigator.pendingPoint != null || navigator.selectedClosureID != null) {
                        navigator.cancelHold()
                        return@MapGestureLayer true
                    }
                }
                val layout = layouts.firstOrNull { it.rect.contains(x, y) }
                layout?.let { boothsByID[it.boothID] }?.let { unifier.showCorporateDetail(it) }
                true
            },
            popoverContent = { offset, currentZoom, viewportSize ->
                if (navigator != null) {
                    MapRouteHoldLayer(navigator, SPACE_SIZE, offset, currentZoom, viewportSize)
                }
            }
        ) {
            Box {
                MapImageLayer(
                    bitmap = image,
                    canvasWidth = canvasWidth,
                    canvasHeight = canvasHeight,
                    darkenInDarkMode = darkenMapInDarkMode
                )
                CorporateCutLayer(layouts, database.corporate, canvasWidth, canvasHeight)
                CorporateFavoritesLayer(layouts, favoriteColors, canvasWidth, canvasHeight)
                CorporateVisitedLayer(
                    layouts = layouts,
                    visitedBoothIDs = visitedBoothIDs - navigator?.route?.stops?.map { it.id }.orEmpty().toSet(),
                    favoriteBoothIDs = favoriteColors.keys,
                    darkenInDarkMode = darkenMapInDarkMode,
                    canvasWidth = canvasWidth,
                    canvasHeight = canvasHeight
                )
                if (navigator != null) {
                    MapRouteLayer(navigator, SPACE_SIZE, canvasWidth, canvasHeight)
                }
                MapHighlightLayer(mapper = mapper, canvasWidth = canvasWidth, canvasHeight = canvasHeight)
            }
        }
    }
}

private val SPACE_SIZE = Navigator.PLANNING_SPACE_SIZE.toInt()
