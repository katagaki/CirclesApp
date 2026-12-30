package com.tsubuzaki.circlesgo.state

import android.content.Context
import android.graphics.Bitmap
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.DataFetcher
import com.tsubuzaki.circlesgo.database.tables.LayoutCatalogMapping
import com.tsubuzaki.circlesgo.database.types.LayoutType
import com.tsubuzaki.circlesgo.wayfinding.GuideSession
import com.tsubuzaki.circlesgo.wayfinding.PlannedRoute
import com.tsubuzaki.circlesgo.wayfinding.RouteAction
import com.tsubuzaki.circlesgo.wayfinding.RouteClosure
import com.tsubuzaki.circlesgo.wayfinding.RouteClosureLine
import com.tsubuzaki.circlesgo.wayfinding.RouteHall
import com.tsubuzaki.circlesgo.wayfinding.RoutePlanner
import com.tsubuzaki.circlesgo.wayfinding.RoutePoint
import com.tsubuzaki.circlesgo.wayfinding.RouteRect
import com.tsubuzaki.circlesgo.wayfinding.RouteStep
import com.tsubuzaki.circlesgo.wayfinding.RouteStop
import com.tsubuzaki.circlesgo.wayfinding.RouteStopRequest
import com.tsubuzaki.circlesgo.wayfinding.RouteTable
import com.tsubuzaki.circlesgo.wayfinding.WalkableMap
import com.tsubuzaki.circlesgo.wayfinding.buildCorporate
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.wayfinding.closureCells
import com.tsubuzaki.circlesgo.wayfinding.entrances
import com.tsubuzaki.circlesgo.wayfinding.instruction
import com.tsubuzaki.circlesgo.wayfinding.narrowestCrossing
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min

/** Plans a walk through the favourites on the open hall map and steps through it. */
class Navigator(
    private val context: Context,
    private val database: CatalogDatabase,
    private val visitsState: VisitsState,
    private val corporate: CorporateState,
    private val scope: CoroutineScope
) {

    data class GuideContext(
        val eventNumber: Int,
        val mapID: Int,
        val mapName: String,
        val hall: ComiketHall?,
        val day: Int,
        val layouts: Map<LayoutCatalogMapping, List<Int>>,
        val favoriteColors: Map<Int, WebCatalogColor>,
        val visitedCircleIDs: List<Int>,
        val colorPriority: List<WebCatalogColor>?,
        val corporateFloor: CorporateState.Floor? = null,
        val corporateBooths: List<CorporateBooth> = emptyList()
    ) {
        val isCorporate: Boolean get() = corporateFloor != null
    }

    enum class Mode { EFFICIENT, PRIORITIZED }

    private val prefs by lazy { context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE) }

    var route by mutableStateOf<PlannedRoute?>(null)
        private set
    var stepIndex by mutableStateOf(0)
        private set
    var isPlanning by mutableStateOf(false)
        private set
    var origin by mutableStateOf<RoutePoint?>(null)
        private set
    var closures by mutableStateOf<List<RouteClosure>>(emptyList())
        private set
    var skippedSpaces by mutableStateOf<List<String>>(emptyList())
        private set
    var halls by mutableStateOf<List<RouteHall>>(emptyList())
        private set
    var pendingPoint by mutableStateOf<RoutePoint?>(null)
        private set
    var selectedClosureID by mutableStateOf<String?>(null)
        private set
    var isNoStopsAlertPresented by mutableStateOf(false)
        private set
    var isTrapped by mutableStateOf(false)
        private set
    var isFinished by mutableStateOf(false)
        private set

    /** Where a visitor can walk in the open hall, kept once read off the map image. */
    var walkableMap by mutableStateOf<WalkableMap?>(null)
        private set

    /** Favourites of each colour on the open map, for the colour order screen. */
    var priorityCounts by mutableStateOf<Map<WebCatalogColor, Int>>(emptyMap())
        private set

    /** Set while the colour order screen is up; called with the colours chosen. */
    var priorityRequest by mutableStateOf<((List<WebCatalogColor>) -> Unit)?>(null)
        private set

    var hasSeenOnboarding by mutableStateOf(false)
        private set
    var hidesSafetyAlert by mutableStateOf(false)
        private set
    var showsPictureInPicture by mutableStateOf(false)
        private set

    private var guideContext: GuideContext? = null
    private var remainingStopIDs: Set<Int>? = null
    private var walkableMapKey: String? = null
    private var planningJob: Job? = null
    private var retryJob: Job? = null
    private var hallsJob: Job? = null
    private var savedSession: GuideSession? = null

    init {
        scope.launch {
            val (seen, hides, session) = withContext(Dispatchers.IO) {
                Triple(
                    prefs.getBoolean(HAS_SEEN_ONBOARDING_KEY, false),
                    prefs.getBoolean(HIDES_SAFETY_ALERT_KEY, false),
                    GuideSession.load(context)
                )
            }
            showsPictureInPicture = prefs.getBoolean(SHOWS_PICTURE_IN_PICTURE_KEY, false)
            hasSeenOnboarding = seen
            hidesSafetyAlert = hides
            savedSession = session
        }
    }

    val isActive: Boolean get() = route != null || isPlanning || isTrapped

    val currentStep: RouteStep?
        get() = route?.steps?.getOrNull(stepIndex)

    val currentStop: RouteStop?
        get() {
            val step = currentStep ?: return null
            return route?.stops?.getOrNull(step.stopIndex)
        }

    /**
     * Where the visitor is standing: the start of the step they are on while a route is up,
     * so it follows them as they step through it, otherwise the spot they long-pressed.
     */
    val currentLocation: RoutePoint?
        get() {
            if (isFinished) currentStep?.path?.lastOrNull()?.let { return it }
            currentStep?.path?.firstOrNull()?.let { return it }
            return origin
        }

    val currentInstruction: String?
        get() {
            val step = currentStep ?: return null
            val stop = currentStop ?: return null
            return step.instruction(context, stop)
        }

    val activeClosures: List<RouteClosure> get() = closures.filter { it.isActive }

    val canReportBlocked: Boolean
        get() = when (currentStep?.action) {
            null, is RouteAction.Begin, is RouteAction.Entrance, is RouteAction.Enter -> false
            is RouteAction.Turn, is RouteAction.Arrive, is RouteAction.Exit -> true
        }

    fun setHasSeenOnboarding() {
        hasSeenOnboarding = true
        prefs.edit { putBoolean(HAS_SEEN_ONBOARDING_KEY, true) }
    }

    fun setHidesSafetyAlert() {
        hidesSafetyAlert = true
        prefs.edit { putBoolean(HIDES_SAFETY_ALERT_KEY, true) }
    }

    fun changeShowsPictureInPicture(shows: Boolean) {
        showsPictureInPicture = shows
        prefs.edit { putBoolean(SHOWS_PICTURE_IN_PICTURE_KEY, shows) }
    }

    var storedColorOrder: String
        get() = prefs.getString(COLOR_PRIORITY_KEY, "") ?: ""
        set(value) = prefs.edit { putString(COLOR_PRIORITY_KEY, value) }

    var storedColorExclusions: String
        get() = prefs.getString(COLOR_EXCLUDED_KEY, "") ?: ""
        set(value) = prefs.edit { putString(COLOR_EXCLUDED_KEY, value) }

    fun openPriority(counts: Map<WebCatalogColor, Int>, onChoose: (List<WebCatalogColor>) -> Unit) {
        priorityCounts = counts
        priorityRequest = onChoose
    }

    fun closePriority() {
        priorityRequest = null
    }

    fun start(guideContext: GuideContext) {
        this.guideContext = guideContext
        savedSession = null
        remainingStopIDs = null
        plan()
    }

    fun dismissNoStops() {
        isNoStopsAlertPresented = false
    }

    fun plan() {
        val guide = guideContext ?: return
        planningJob?.cancel()
        isPlanning = true
        planningJob = scope.launch {
            val key = if (guide.isCorporate) corporateMapKey(guide.eventNumber) else mapKey(guide.mapID, guide.day)
            val outcome = makeRoute(
                guide, origin, activeClosures, remainingStopIDs,
                if (walkableMapKey == key) walkableMap else null
            )
            if (!this.isActive) return@launch
            outcome.map?.let {
                walkableMap = it
                walkableMapKey = key
            }
            if (outcome.halls.isNotEmpty()) halls = outcome.halls
            val planned = outcome.route?.takeIf { it.steps.isNotEmpty() }
            val trapped = planned == null && outcome.route?.skippedSpaces?.isNotEmpty() == true
            route = planned
            skippedSpaces = outcome.route?.skippedSpaces ?: emptyList()
            stepIndex = 0
            isFinished = false
            isPlanning = false
            isTrapped = trapped
            if (planned == null && !trapped) isNoStopsAlertPresented = true
            persist()
            if (trapped) retryWhenClosuresLapse()
        }
    }

    // Long Press

    fun hold(x: Float, y: Float, spaceSize: Int) {
        val scale = PLANNING_SPACE_SIZE / spaceSize
        selectedClosureID = null
        pendingPoint = RoutePoint(x * scale, y * scale)
    }

    val pendingClosureLine: Pair<RoutePoint, RoutePoint>?
        get() {
            val point = pendingPoint ?: return null
            val map = walkableMap ?: return null
            return RoutePlanner.line(map.closureCells(point), map)
        }

    /** The lines across every closed way, drawn whether or not a route is up. */
    val closureLines: List<RouteClosureLine>
        get() {
            val map = walkableMap ?: return emptyList()
            return RoutePlanner.seal(activeClosures, map).second
        }

    fun cancelHold() {
        pendingPoint = null
        selectedClosureID = null
    }

    fun setOriginAtHold() {
        val point = pendingPoint ?: return
        origin = point
        pendingPoint = null
        keepRemainingStops()
        if (guideContext != null) plan()
    }

    /**
     * The lines where neighbouring halls meet. Where the printed ranges overlap, the
     * boundary is taken as the middle of the overlap.
     */
    val hallBoundaries: List<Double>
        get() = if (guideContext?.isCorporate == true || walkableMapKey?.startsWith(CORPORATE_MAP_KEY_PREFIX) == true) {
            emptyList()
        } else {
            halls.zipWithNext { left, right -> (left.rect.maxX + right.rect.minX) / 2.0 }
        }

    /** Runs before planning, so hall boundaries can be closed without a route. */
    fun loadHalls(mapID: Int) {
        hallsJob?.cancel()
        hallsJob = scope.launch {
            val fetcher = DataFetcher(database.getTextDatabase())
            halls = withContext(Dispatchers.IO) { fetcher.hallAreas(mapID) }
        }
    }

    /** Runs before planning, so closures and the origin pin work without a route. */
    fun loadCorporateMap(eventNumber: Int, floor: CorporateState.Floor, booths: List<CorporateBooth>) {
        hallsJob?.cancel()
        hallsJob = scope.launch {
            val key = corporateMapKey(eventNumber)
            if (walkableMapKey == key) return@launch
            val built = buildCorporateMap(floor, booths) ?: return@launch
            if (!this.isActive) return@launch
            walkableMap = built.first
            halls = built.second
            walkableMapKey = key
        }
    }

    private var openMapKey: String? = null

    /**
     * A route only makes sense on the map it was planned on, so opening another map ends it
     * and drops its closures. The first map shown after launch is not a change.
     */
    fun enterMap(key: String) {
        if (openMapKey == key) return
        if (openMapKey != null) {
            if (isActive) end()
            clearClosures()
        }
        openMapKey = key
    }

    fun closeHallsAtHold() {
        val point = pendingPoint ?: return
        val boundary = hallBoundaries.minByOrNull { abs(it - point.x) } ?: return
        closures = closures + RouteClosure.create(RoutePoint(boundary, point.y), hallBoundaryX = boundary)
        pendingPoint = null
        replanFromCurrentStep()
    }

    fun closePathAtHold() {
        val point = pendingPoint ?: return
        closures = closures + RouteClosure.create(point)
        pendingPoint = null
        replanFromCurrentStep()
    }

    // Closures

    fun reportBlocked() {
        val route = route ?: return
        val step = currentStep ?: return
        if (!canReportBlocked) return
        val next = route.steps.getOrNull(stepIndex + 1)
        val stretch = if (!step.isArrival && next != null && next.stopIndex == step.stopIndex && next.path.size > 1) {
            next.path.take(12)
        } else {
            step.path
        }
        val crossing = walkableMap?.narrowestCrossing(stretch)
        val closure = if (crossing != null) {
            RouteClosure.create(crossing.first, across = crossing.second)
        } else {
            RouteClosure.create(stretch[stretch.size / 2])
        }
        closures = closures + closure
        replanFromCurrentStep()
    }

    fun selectClosure(x: Float, y: Float, spaceSize: Int): Boolean {
        val scale = PLANNING_SPACE_SIZE / spaceSize
        val targetX = x * scale
        val targetY = y * scale
        val closure = activeClosures.firstOrNull {
            hypot(it.point.x - targetX, it.point.y - targetY) < PLANNING_SPACE_SIZE
        } ?: return false
        pendingPoint = null
        selectedClosureID = closure.id
        return true
    }

    fun reopenSelectedClosure() {
        val id = selectedClosureID ?: return
        closures = closures.filter { it.id != id }
        selectedClosureID = null
        replanFromCurrentStep()
    }

    val selectedClosure: RouteClosure? get() = closures.firstOrNull { it.id == selectedClosureID }

    val selectedClosureIsHallBoundary: Boolean get() = selectedClosure?.hallBoundaryX != null

    fun clearClosures() {
        hallsJob?.cancel()
        closures = emptyList()
        halls = emptyList()
        walkableMap = null
        walkableMapKey = null
        pendingPoint = null
        selectedClosureID = null
        origin = null
    }

    /**
     * Every way out is closed. Closures lapse on their own, so the route is planned again
     * as soon as the first of them does.
     */
    private fun retryWhenClosuresLapse() {
        retryJob?.cancel()
        val next = activeClosures.minOfOrNull { it.expiresAt } ?: return
        retryJob = scope.launch {
            delay(max(1000L, next - System.currentTimeMillis() + 1000L))
            if (isTrapped) plan()
        }
    }

    private fun keepRemainingStops() {
        val route = route ?: return
        val step = currentStep ?: return
        remainingStopIDs = route.stops.drop(step.stopIndex).map { it.id }.toSet()
    }

    private fun replanFromCurrentStep() {
        if (guideContext == null) return
        val step = currentStep
        if (step != null && !step.isStart) step.path.firstOrNull()?.let { origin = it }
        keepRemainingStops()
        plan()
    }

    fun next() {
        val route = route ?: return
        if (stepIndex + 1 >= route.steps.size) return
        stepIndex += 1
        persist()
    }

    fun previous() {
        if (isFinished) {
            isFinished = false
            persist()
            return
        }
        if (stepIndex <= 0) return
        stepIndex -= 1
        persist()
    }

    /**
     * Moves past the current step without marking anything; past the last stop, the
     * visitor is told they are done, and the route stays up until they end it.
     */
    fun skip() {
        val route = route
        if (route != null && stepIndex + 1 < route.steps.size) {
            next()
        } else if (route != null && !isFinished) {
            isFinished = true
            persist()
        }
    }

    /** The map the route was planned on, in the same pixels as its points. */
    suspend fun activeMapImage(): Bitmap? = withContext(Dispatchers.IO) {
        val guide = guideContext ?: return@withContext null
        val floor = guide.corporateFloor
        if (floor != null) {
            database.corporate.mapImage(floor.map.area)
        } else {
            guide.hall?.let { database.mapImage(it.value, guide.day, true) }
        }
    }

    val activeEventNumber: Int? get() = guideContext?.eventNumber
    val circleVisits get() = visitsState.visits
    val boothVisits get() = corporate.visits

    fun setVisited(stop: RouteStop, eventNumber: Int, visited: Boolean) {
        if (stop.isCorporate) {
            corporate.setVisited(stop.circleID, eventNumber, visited)
        } else if (visitsState.isVisited(stop.circleID, eventNumber) != visited) {
            visitsState.toggleVisit(stop.circleID, eventNumber)
        }
    }

    fun end() {
        planningJob?.cancel()
        retryJob?.cancel()
        route = null
        origin = null
        pendingPoint = null
        selectedClosureID = null
        skippedSpaces = emptyList()
        isTrapped = false
        isFinished = false
        isPlanning = false
        stepIndex = 0
        guideContext = null
        remainingStopIDs = null
        savedSession = null
        GuideSession.remove(context)
    }

    // Persistence

    private fun persist() {
        val guide = guideContext
        if (guide == null || (route == null && !isTrapped)) {
            GuideSession.remove(context)
            return
        }
        GuideSession(
            eventNumber = guide.eventNumber, mapID = guide.mapID, day = guide.day,
            favoriteColors = guide.favoriteColors.mapValues { it.value.value },
            visitedCircleIDs = guide.visitedCircleIDs,
            colorPriority = guide.colorPriority?.map { it.value },
            route = route, stepIndex = stepIndex, origin = origin,
            closures = activeClosures, skippedSpaces = skippedSpaces,
            remainingStopIDs = remainingStopIDs, isTrapped = isTrapped, isFinished = isFinished,
            isCorporate = guide.isCorporate
        ).save(context)
    }

    fun resume(
        eventNumber: Int, mapID: Int, mapName: String, hall: ComiketHall, day: Int,
        layouts: Map<LayoutCatalogMapping, List<Int>>
    ) {
        val session = savedSession ?: return
        if (isActive || guideContext != null || layouts.isEmpty() || session.isCorporate ||
            session.eventNumber != eventNumber || session.mapID != mapID || session.day != day
        ) return
        savedSession = null
        guideContext = GuideContext(
            eventNumber = eventNumber, mapID = mapID, mapName = mapName, hall = hall, day = day,
            layouts = layouts,
            favoriteColors = session.favoriteColors.mapValues { WebCatalogColor.fromValue(it.value) },
            visitedCircleIDs = session.visitedCircleIDs,
            colorPriority = session.colorPriority?.map { WebCatalogColor.fromValue(it) }
        )
        restore(session)
    }

    /** Picks up a corporate session left when the app last closed, once the booth map is open. */
    fun resumeCorporate(eventNumber: Int, floor: CorporateState.Floor, booths: List<CorporateBooth>) {
        val session = savedSession ?: return
        if (isActive || guideContext != null || !session.isCorporate || session.eventNumber != eventNumber) return
        savedSession = null
        guideContext = GuideContext(
            eventNumber = eventNumber, mapID = CORPORATE_MAP_ID, mapName = "", hall = null, day = CORPORATE_MAP_ID,
            layouts = emptyMap(),
            favoriteColors = session.favoriteColors.mapValues { WebCatalogColor.fromValue(it.value) },
            visitedCircleIDs = session.visitedCircleIDs,
            colorPriority = session.colorPriority?.map { WebCatalogColor.fromValue(it) },
            corporateFloor = floor,
            corporateBooths = booths
        )
        restore(session)
    }

    private fun restore(session: GuideSession) {
        remainingStopIDs = session.remainingStopIDs
        closures = session.closures.filter { it.isActive }
        origin = session.origin
        val saved = session.route
        if (saved == null || session.isTrapped || saved.steps.isEmpty()) {
            plan()
            return
        }
        route = saved
        stepIndex = session.stepIndex.coerceIn(0, saved.steps.size - 1)
        skippedSpaces = session.skippedSpaces
        isFinished = session.isFinished
    }

    // Planning

    private class Outcome(
        val route: PlannedRoute?,
        val map: WalkableMap?,
        val halls: List<RouteHall> = emptyList()
    )

    private suspend fun tables(mapID: Int): List<RouteTable> {
        val fetcher = DataFetcher(database.getTextDatabase())
        val layouts = fetcher.layoutMappings(mapID, true)
        val blockNames = withContext(Dispatchers.IO) { database.blocks().associate { it.id to it.name } }
        return layouts.map { layout ->
            RouteTable(
                rect = RouteRect(
                    layout.positionX.toDouble(), layout.positionY.toDouble(),
                    PLANNING_SPACE_SIZE, PLANNING_SPACE_SIZE
                ),
                blockName = blockNames[layout.blockID] ?: "",
                opensSideways = layout.opensSideways
            )
        }
    }

    private suspend fun buildMap(hall: ComiketHall, day: Int, tables: List<RouteTable>): WalkableMap? =
        withContext(Dispatchers.Default) {
            val image = database.mapImage(hall.value, day, true) ?: return@withContext null
            runCatching { WalkableMap.build(image, tables, hall.entrances) }.getOrNull()
        }

    private suspend fun buildCorporateMap(
        floor: CorporateState.Floor,
        booths: List<CorporateBooth>
    ): Pair<WalkableMap, List<RouteHall>>? = withContext(Dispatchers.Default) {
        val image = database.corporate.mapImage(floor.map.area) ?: return@withContext null
        runCatching { WalkableMap.buildCorporate(image, corporateTables(floor, booths)) }.getOrNull()
    }

    private fun corporateTables(floor: CorporateState.Floor, booths: List<CorporateBooth>): List<RouteTable> {
        val numbers = booths.associate { it.id to it.boothNumber.toString() }
        return floor.layouts.map { layout ->
            RouteTable(
                rect = RouteRect(
                    layout.left.toDouble(), layout.top.toDouble(),
                    layout.width.toDouble(), layout.height.toDouble()
                ),
                blockName = numbers[layout.boothID] ?: "",
                opensSideways = layout.height >= layout.width
            )
        }
    }

    private suspend fun makeCorporateRoute(
        guide: GuideContext, origin: RoutePoint?, closures: List<RouteClosure>,
        remainingStopIDs: Set<Int>?, cached: WalkableMap?
    ): Outcome {
        val floor = guide.corporateFloor ?: return Outcome(null, null)
        val visited = guide.visitedCircleIDs.toSet()
        val boothsByID = guide.corporateBooths.associateBy { it.id }
        val rectsByBoothID = HashMap<Int, RouteRect>()
        for (layout in floor.layouts) {
            val rect = RouteRect(
                layout.left.toDouble(), layout.top.toDouble(), layout.width.toDouble(), layout.height.toDouble()
            )
            rectsByBoothID[layout.boothID] = rectsByBoothID[layout.boothID]?.union(rect) ?: rect
        }
        val requests = guide.favoriteColors.mapNotNull { (boothID, color) ->
            if (remainingStopIDs != null && boothID !in remainingStopIDs) return@mapNotNull null
            if (boothID in visited) return@mapNotNull null
            if (guide.colorPriority != null && color !in guide.colorPriority) return@mapNotNull null
            val booth = boothsByID[boothID] ?: return@mapNotNull null
            val rect = rectsByBoothID[boothID] ?: return@mapNotNull null
            RouteStopRequest(
                webCatalogID = boothID, circleID = boothID, name = booth.name,
                spaceName = booth.boothNumber.toString(), spaceRect = rect,
                opensSideways = rect.height >= rect.width,
                rank = guide.colorPriority?.indexOf(color)?.takeIf { it >= 0 } ?: 0,
                colorRawValue = color.value, isCorporate = true
            )
        }
        if (requests.isEmpty()) return Outcome(null, null)

        var map = cached
        var halls = if (cached != null) this.halls else emptyList()
        if (map == null) {
            val built = buildCorporateMap(floor, guide.corporateBooths) ?: return Outcome(null, null)
            map = built.first
            halls = built.second
        }
        val floorRequests = requestsOnOneFloor(requests, halls, origin)
        val route = withContext(Dispatchers.Default) {
            RoutePlanner.plan(map, floorRequests, origin, closures, halls)
        }
        return Outcome(route, map, halls)
    }

    private fun requestsOnOneFloor(
        requests: List<RouteStopRequest>, halls: List<RouteHall>, origin: RoutePoint?
    ): List<RouteStopRequest> {
        if (halls.size < 2) return requests
        fun floorIndex(x: Double, y: Double): Int? =
            halls.indexOfFirst { x >= it.rect.minX && x < it.rect.maxX && y >= it.rect.minY && y < it.rect.maxY }
                .takeIf { it >= 0 }
        fun requestFloor(request: RouteStopRequest): Int? =
            floorIndex(request.spaceRect.x + request.spaceRect.width / 2, request.spaceRect.y + request.spaceRect.height / 2)
        val floor = origin?.let { floorIndex(it.x, it.y) }
            ?: requests.mapNotNull { requestFloor(it) }.groupingBy { it }.eachCount().maxByOrNull { it.value }?.key
            ?: return requests
        return requests.filter { requestFloor(it) == floor }
    }

    private suspend fun makeRoute(
        guide: GuideContext, origin: RoutePoint?, closures: List<RouteClosure>,
        remainingStopIDs: Set<Int>?, cached: WalkableMap?
    ): Outcome {
        if (guide.isCorporate) return makeCorporateRoute(guide, origin, closures, remainingStopIDs, cached)
        val stopIDs = mutableListOf<Int>()
        val layoutsByStop = HashMap<Int, Pair<LayoutCatalogMapping, Int>>()
        for ((layout, webCatalogIDs) in guide.layouts) {
            for (webCatalogID in webCatalogIDs) {
                val color = guide.favoriteColors[webCatalogID] ?: continue
                if (remainingStopIDs != null && webCatalogID !in remainingStopIDs) continue
                if (guide.colorPriority != null && color !in guide.colorPriority) continue
                stopIDs.add(webCatalogID)
                layoutsByStop[webCatalogID] = layout to webCatalogIDs.size
            }
        }
        if (stopIDs.isEmpty()) return Outcome(null, null)

        val fetcher = DataFetcher(database.getTextDatabase())
        val tables = tables(guide.mapID)
        val tableLayouts = fetcher.layoutMappings(guide.mapID, true)
        val circles = fetcher.routeCircles(stopIDs)
        val visited = fetcher.webCatalogIDs(guide.visitedCircleIDs).toSet()
        val halls = fetcher.hallAreas(guide.mapID)

        val space = PLANNING_SPACE_SIZE
        val positions = tableLayouts.associateBy { it.viewID() }
        val requests = stopIDs.filter { it !in visited }.mapNotNull { webCatalogID ->
            val circle = circles[webCatalogID] ?: return@mapNotNull null
            val (layout, count) = layoutsByStop[webCatalogID] ?: return@mapNotNull null
            val position = positions[layout.viewID()] ?: return@mapNotNull null
            val opensSideways = layout.opensSideways
            val isReversed = layout.layoutType == LayoutType.A_ON_BOTTOM || layout.layoutType == LayoutType.A_ON_RIGHT
            val total = max(count, 1).toDouble()
            val index = min(
                if (isReversed) count - 1 - circle.spaceNumberSuffix else circle.spaceNumberSuffix,
                count - 1
            ).toDouble()
            val baseX = position.positionX.toDouble()
            val baseY = position.positionY.toDouble()
            val rect = if (opensSideways) {
                RouteRect(baseX + index * space / total, baseY, space / total, space)
            } else {
                RouteRect(baseX, baseY + index * space / total, space, space / total)
            }
            val color = guide.favoriteColors[webCatalogID] ?: WebCatalogColor.UNCOLORED
            RouteStopRequest(
                webCatalogID = webCatalogID, circleID = circle.circleID, name = circle.name,
                spaceName = circle.spaceName, spaceRect = rect, opensSideways = opensSideways,
                rank = guide.colorPriority?.indexOf(color)?.takeIf { it >= 0 } ?: 0,
                colorRawValue = color.value
            )
        }
        if (requests.isEmpty()) return Outcome(null, null)

        val hall = guide.hall ?: return Outcome(null, null)
        val map = cached ?: buildMap(hall, guide.day, tables) ?: return Outcome(null, null)
        val route = withContext(Dispatchers.Default) {
            RoutePlanner.plan(map, requests, origin, closures, halls)
        }
        return Outcome(route, map, halls)
    }

    companion object {
        const val PLANNING_SPACE_SIZE: Double = 40.0

        private const val PREFS_NAME = "route_prefs"
        private const val HAS_SEEN_ONBOARDING_KEY = "Route.HasSeenOnboarding"
        private const val HIDES_SAFETY_ALERT_KEY = "Route.HidesSafetyAlert"
        private const val SHOWS_PICTURE_IN_PICTURE_KEY = "Guide.ShowsPictureInPicture"
        private const val COLOR_PRIORITY_KEY = "Route.ColorPriority"
        private const val COLOR_EXCLUDED_KEY = "Route.ColorExcluded"

        const val CORPORATE_MAP_ID: Int = -1

        private const val CORPORATE_MAP_KEY_PREFIX = "corporate-"

        private fun mapKey(mapID: Int, day: Int): String = "$day-$mapID"

        private fun corporateMapKey(eventNumber: Int): String = "$CORPORATE_MAP_KEY_PREFIX$eventNumber"

        private val LayoutCatalogMapping.opensSideways: Boolean
            get() = layoutType != LayoutType.A_ON_TOP && layoutType != LayoutType.A_ON_BOTTOM
    }
}
