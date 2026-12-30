package com.tsubuzaki.circlesgo.state

import android.graphics.PointF
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.database.tables.LayoutCatalogMapping
import com.tsubuzaki.circlesgo.database.types.LayoutType
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

class Mapper {
    typealias Layouts = Map<LayoutCatalogMapping, List<Int>>

    var viewport: MapViewport? = null

    private val _canvasWidth = MutableStateFlow(0.dp)
    val canvasWidth: StateFlow<Dp> = _canvasWidth

    private val _canvasHeight = MutableStateFlow(0.dp)
    val canvasHeight: StateFlow<Dp> = _canvasHeight

    private val _layouts = MutableStateFlow<Layouts>(emptyMap())
    val layouts: StateFlow<Layouts> = _layouts

    val popoverWidth: Float = 240f
    val popoverHeight: Float = (16f * 2) + (65f * 2) + 8f
    val popoverDistance: Float = 8f
    val popoverEdgePadding: Float = 8f

    private val _popoverData = MutableStateFlow<PopoverData?>(null)
    val popoverData: StateFlow<PopoverData?> = _popoverData

    private val _scrollToPosition = MutableStateFlow<PointF?>(null)
    val scrollToPosition: StateFlow<PointF?> = _scrollToPosition

    private val _highlightData = MutableStateFlow<HighlightData?>(null)
    val highlightData: StateFlow<HighlightData?> = _highlightData

    private val _highlightTarget = MutableStateFlow<ComiketCircle?>(null)
    val highlightTarget: StateFlow<ComiketCircle?> = _highlightTarget

    fun setCanvasSize(width: Dp, height: Dp) {
        _canvasWidth.value = width
        _canvasHeight.value = height
    }

    fun setLayouts(layouts: Layouts) {
        _layouts.value = layouts
        val popover = _popoverData.value ?: return
        if (layouts[popover.layout] != popover.webCatalogIDs) {
            _popoverData.value = null
        }
    }

    fun removeAllLayouts() {
        _layouts.value = emptyMap()
    }

    fun setPopoverData(data: PopoverData?) {
        _popoverData.value = data
    }

    fun togglePopoverAt(x: Float, y: Float, spaceSize: Int) {
        val layouts = _layouts.value
        val popover = layouts.layoutAt(x, y, spaceSize)?.let { layout ->
            PopoverData(
                layout = layout,
                webCatalogIDs = layouts[layout].orEmpty(),
                reversed = layout.layoutType == LayoutType.A_ON_BOTTOM || layout.layoutType == LayoutType.A_ON_RIGHT,
                sourceRect = layout.rect(spaceSize)
            )
        }
        _popoverData.value = popover?.takeIf { it.id != _popoverData.value?.id }
    }

    fun setScrollToPosition(position: PointF?) {
        _scrollToPosition.value = position
    }

    fun clearScrollToPosition() {
        _scrollToPosition.value = null
    }

    fun setHighlightData(data: HighlightData?) {
        _highlightData.value = data
    }

    fun setHighlightTarget(target: ComiketCircle?) {
        _highlightTarget.value = target
    }

    fun highlightCircle(spaceSize: Int): Boolean {
        val circle = _highlightTarget.value ?: return false
        val blockID = circle.blockID
        val spaceNumber = circle.spaceNumber
        val spaceNumberSuffix = circle.spaceNumberSuffix

        val entry = _layouts.value.entries.firstOrNull { (layout, _) ->
            layout.blockID == blockID && layout.spaceNumber == spaceNumber
        } ?: return false

        val layout = entry.key
        val webCatalogIDs = entry.value
        val count = webCatalogIDs.size
        if (count == 0) return false

        var circleIndex = spaceNumberSuffix
        if (layout.layoutType == LayoutType.A_ON_BOTTOM || layout.layoutType == LayoutType.A_ON_RIGHT) {
            circleIndex = count - 1 - spaceNumberSuffix
        }

        val highlightRect = layout.rect(spaceSize, circleIndex, count)

        val scrollPosition = PointF(highlightRect.centerX(), highlightRect.centerY())

        _popoverData.value = null
        _scrollToPosition.value = scrollPosition
        _highlightData.value = HighlightData(
            sourceRect = highlightRect,
            shouldBlink = true
        )

        return true
    }
}

/** The space at a point. Areas can sit inside others, so the smallest one wins. */
fun Mapper.Layouts.layoutAt(x: Float, y: Float, spaceSize: Int): LayoutCatalogMapping? =
    keys.filter { it.rect(spaceSize).contains(x, y) }
        .minByOrNull { layout -> layout.rect(spaceSize).let { it.width() * it.height() } }
