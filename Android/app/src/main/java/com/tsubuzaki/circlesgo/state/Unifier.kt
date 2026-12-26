package com.tsubuzaki.circlesgo.state

import com.tsubuzaki.circlesgo.customevents.AddCircleRequest
import com.tsubuzaki.circlesgo.customevents.MapEditRequest
import com.tsubuzaki.circlesgo.customevents.SharedMapImportRequest
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

class Unifier {
    private val _isPresenting = MutableStateFlow(false)
    val isPresenting: StateFlow<Boolean> = _isPresenting

    private val _sidebarPosition = MutableStateFlow(SidebarPosition.LEADING)
    val sidebarPosition: StateFlow<SidebarPosition> = _sidebarPosition

    private val _currentPath = MutableStateFlow<UnifiedPath?>(UnifiedPath.CIRCLES)
    val currentPath: StateFlow<UnifiedPath?> = _currentPath

    private val _sheetPath = MutableStateFlow<List<UnifiedPath>>(emptyList())
    val sheetPath: StateFlow<List<UnifiedPath>> = _sheetPath

    private val _panelStack = MutableStateFlow<List<PanelDestination>>(listOf(PanelDestination.Tabs))
    val panelStack: StateFlow<List<PanelDestination>> = _panelStack

    private val _isMyComiketPresenting = MutableStateFlow(false)
    val isMyComiketPresenting: StateFlow<Boolean> = _isMyComiketPresenting

    private val _isGoingToSignOut = MutableStateFlow(false)
    val isGoingToSignOut: StateFlow<Boolean> = _isGoingToSignOut

    private val _selectedCircle = MutableStateFlow<ComiketCircle?>(null)
    val selectedCircle: StateFlow<ComiketCircle?> = _selectedCircle

    private val _isSearchActive = MutableStateFlow(false)
    val isSearchActive: StateFlow<Boolean> = _isSearchActive

    private val _isEventDataPresenting = MutableStateFlow(false)
    val isEventDataPresenting: StateFlow<Boolean> = _isEventDataPresenting

    fun setIsEventDataPresenting(value: Boolean) {
        _isEventDataPresenting.value = value
    }

    private val _addCircleRequest = MutableStateFlow<AddCircleRequest?>(null)
    val addCircleRequest: StateFlow<AddCircleRequest?> = _addCircleRequest

    fun requestAddCircle(request: AddCircleRequest = AddCircleRequest()) {
        _addCircleRequest.value = request
    }

    fun clearAddCircleRequest() {
        _addCircleRequest.value = null
    }

    private val _mapEditRequest = MutableStateFlow<MapEditRequest?>(null)
    val mapEditRequest: StateFlow<MapEditRequest?> = _mapEditRequest

    fun requestMapEdit(eventId: String, mapId: Int) {
        _mapEditRequest.value = MapEditRequest(eventId, mapId)
    }

    fun clearMapEditRequest() {
        _mapEditRequest.value = null
    }

    private val _shareEventId = MutableStateFlow<String?>(null)
    val shareEventId: StateFlow<String?> = _shareEventId

    fun requestShareEvent(eventId: String) {
        _shareEventId.value = eventId
    }

    fun clearShareEvent() {
        _shareEventId.value = null
    }

    private val _sharedMapImportRequest = MutableStateFlow<SharedMapImportRequest?>(null)
    val sharedMapImportRequest: StateFlow<SharedMapImportRequest?> = _sharedMapImportRequest

    fun requestSharedMapImport(request: SharedMapImportRequest) {
        _shareEventId.value = null
        _sharedMapImportRequest.value = request
    }

    fun clearSharedMapImport(request: SharedMapImportRequest) {
        _sharedMapImportRequest.compareAndSet(request, null)
    }

    private val _dataUpdateRequest = MutableStateFlow(0)
    val dataUpdateRequest: StateFlow<Int> = _dataUpdateRequest

    fun requestDataUpdate() {
        _dataUpdateRequest.value += 1
    }

    // Incremented to ask the sheet to collapse to its partial height
    // (e.g. after tapping Show on Map in the circle detail view)
    private val _sheetCollapseRequest = MutableStateFlow(0)
    val sheetCollapseRequest: StateFlow<Int> = _sheetCollapseRequest

    fun requestSheetCollapse() {
        _sheetCollapseRequest.value += 1
    }

    // Raised for keyboard entry, which needs the sheet at full height
    private val _sheetExpandRequest = MutableStateFlow(0)
    val sheetExpandRequest: StateFlow<Int> = _sheetExpandRequest

    fun requestSheetExpand() {
        _sheetExpandRequest.value += 1
    }

    fun show() {
        _isPresenting.value = true
    }

    fun hide() {
        _isPresenting.value = false
    }

    fun close() {
        _isPresenting.value = false
        _currentPath.value = null
        _sheetPath.value = emptyList()
        _panelStack.value = listOf(PanelDestination.Tabs)
    }

    fun setCurrentPath(path: UnifiedPath?) {
        _currentPath.value = path
    }

    fun append(newPath: UnifiedPath) {
        // After close() the tab selection is null; restore the default tab so
        // pushed content renders on top of the tab row instead of replacing it
        if (_currentPath.value == null) {
            _currentPath.value = UnifiedPath.CIRCLES
        }
        _sheetPath.value = _sheetPath.value + newPath
        _isPresenting.value = true
    }

    fun popSheetPath() {
        val current = _sheetPath.value
        if (current.isNotEmpty()) {
            _sheetPath.value = current.dropLast(1)
        }
        val stack = _panelStack.value
        if (stack.size > 1) {
            val popped = stack.last()
            _panelStack.value = stack.dropLast(1)
            if (popped is PanelDestination.CircleDetail && _panelStack.value.none { it is PanelDestination.CircleDetail }) {
                clearCircleDetail()
            }
            if (popped is PanelDestination.CorporateDetail && _panelStack.value.none { it is PanelDestination.CorporateDetail }) {
                _selectedBooth.value = null
            }
        }
    }

    fun setIsMyComiketPresenting(value: Boolean) {
        _isMyComiketPresenting.value = value
    }

    fun setIsGoingToSignOut(value: Boolean) {
        _isGoingToSignOut.value = value
    }

    // Ordered circle IDs constraining previous/next navigation in the
    // detail view (e.g. within a favorite color group); null = id ± 1
    private val _detailNavigationIDs = MutableStateFlow<List<Int>?>(null)
    val detailNavigationIDs: StateFlow<List<Int>?> = _detailNavigationIDs

    fun showCircleDetail(circle: ComiketCircle, navigationIDs: List<Int>? = null) {
        _selectedCircle.value = circle
        _detailNavigationIDs.value = navigationIDs
        val destination = PanelDestination.CircleDetail(circle, navigationIDs)
        val stack = _panelStack.value
        if (stack.lastOrNull() is PanelDestination.CircleDetail) {
            _panelStack.value = stack.dropLast(1) + destination
            _isPresenting.value = true
            return
        }
        _panelStack.value = stack + destination
        append(UnifiedPath.CIRCLE_DETAIL)
    }

    private val _selectedBooth = MutableStateFlow<CorporateBooth?>(null)
    val selectedBooth: StateFlow<CorporateBooth?> = _selectedBooth

    fun showCorporateDetail(booth: CorporateBooth) {
        _selectedBooth.value = booth
        val destination = PanelDestination.CorporateDetail(booth)
        val stack = _panelStack.value
        if (stack.lastOrNull() is PanelDestination.CorporateDetail) {
            _panelStack.value = stack.dropLast(1) + destination
            _isPresenting.value = true
            return
        }
        _panelStack.value = stack + destination
        append(UnifiedPath.CORPORATE_DETAIL)
    }

    fun clearCircleDetail() {
        _selectedCircle.value = null
        _detailNavigationIDs.value = null
    }

    fun clearSheetContent() {
        _sheetPath.value = emptyList()
        _panelStack.value = listOf(PanelDestination.Tabs)
        _selectedCircle.value = null
        _detailNavigationIDs.value = null
        _selectedBooth.value = null
    }

    fun setIsSearchActive(value: Boolean) {
        _isSearchActive.value = value
    }

    fun hasSheetContent(): Boolean {
        return _sheetPath.value.isNotEmpty()
    }

    fun toggleSidebarPosition() {
        _sidebarPosition.value = if (_sidebarPosition.value == SidebarPosition.LEADING) {
            SidebarPosition.TRAILING
        } else {
            SidebarPosition.LEADING
        }
    }
}
