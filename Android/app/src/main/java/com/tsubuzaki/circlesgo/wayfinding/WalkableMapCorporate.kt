package com.tsubuzaki.circlesgo.wayfinding

import android.graphics.Bitmap
import com.tsubuzaki.circlesgo.database.tables.CorporateLayout
import kotlin.math.max
import kotlin.math.min

/**
 * Builds a walkable map for the corporate booth floor plan. Each floor (such as South 4F
 * and West 4F) stays walkable on its own, with no way across, so a route stays on one floor.
 */
fun WalkableMap.Companion.buildCorporate(
    image: Bitmap,
    tables: List<RouteTable>
): Pair<WalkableMap, List<RouteHall>>? {
    val width = image.width
    val height = image.height
    if (width <= 0 || height <= 0 || tables.isEmpty()) return null
    val raster = MapRaster.from(image)

    val thick = Morphology.open(raster.dark, width, height, 7)
    val walls = Morphology.dilate(thick, width, height, 5, 5)
    val zones = Morphology.open(raster.fillOrDark, width, height, 31)

    val tableMask = BooleanArray(width * height)
    for (table in tables) fill(tableMask, table.rect, width, height)

    val edges = EdgeDetector.edges(raster.neutralGray, width, height)
    val enclosed = enclosedRegions(edges, walls, width, height)

    val size = WalkableMap.CELL_SIZE
    val rows = height / size
    val columns = width / size
    val blockedFraction = FloatArray(rows * columns)
    val cellArea = (size * size).toFloat()
    for (row in 0 until rows) {
        for (column in 0 until columns) {
            var blockedCount = 0
            for (y in (row * size) until (row * size + size)) {
                val base = y * width
                for (x in (column * size) until (column * size + size)) {
                    val index = base + x
                    if (walls[index] || raster.dark[index] || zones[index] || tableMask[index] || enclosed[index]) {
                        blockedCount++
                    }
                }
            }
            blockedFraction[row * columns + column] = blockedCount / cellArea
        }
    }

    val floors = corporateFloors(tables.map { it.rect })
    val pad = 12
    val walkable = BooleanArray(rows * columns)
    val floorHalls = mutableListOf<RouteHall>()

    for ((floorIndex, floor) in floors.withIndex()) {
        val cluster = tables.filter { it.rect.midY in floor }
        if (cluster.isEmpty()) continue
        val minX = cluster.minOf { it.rect.minX }
        val maxX = cluster.maxOf { it.rect.maxX }
        val minY = cluster.minOf { it.rect.minY }
        val maxY = cluster.maxOf { it.rect.maxY }
        val minRowLimit = if (floorIndex > 0) {
            max(0, floor.start.toInt() / size + 2)
        } else {
            max(0, minY.toInt() / size - pad)
        }
        val maxRowLimit = if (floorIndex < floors.lastIndex) {
            min(rows - 1, floor.endExclusive.toInt() / size - 2)
        } else {
            min(rows - 1, maxY.toInt() / size + pad)
        }
        val minColumnLimit = max(0, minX.toInt() / size - pad)
        val maxColumnLimit = min(columns - 1, maxX.toInt() / size + pad)
        if (minRowLimit > maxRowLimit || minColumnLimit > maxColumnLimit) continue

        val mask = BooleanArray(rows * columns)
        for (row in minRowLimit..maxRowLimit) {
            for (column in minColumnLimit..maxColumnLimit) {
                val index = row * columns + column
                if (blockedFraction[index] < 0.05f) mask[index] = true
            }
        }
        val component = GridLabels.largestComponent(mask, rows, columns)
        var hasCells = false
        for (row in minRowLimit..maxRowLimit) {
            for (column in minColumnLimit..maxColumnLimit) {
                val index = row * columns + column
                if (component[index]) {
                    walkable[index] = true
                    hasCells = true
                }
            }
        }
        if (!hasCells) continue
        floorHalls.add(
            RouteHall(
                name = corporateFloorName(cluster),
                rect = RouteRect(
                    (minColumnLimit * size).toDouble(),
                    (minRowLimit * size).toDouble(),
                    ((maxColumnLimit - minColumnLimit + 1) * size).toDouble(),
                    ((maxRowLimit - minRowLimit + 1) * size).toDouble()
                )
            )
        )
    }

    val clearance = distanceToObstacle(walkable, rows, columns)
    val stepCost = FloatArray(clearance.size) { 1.0f + 3.0f / max(clearance[it], 1.0f) }
    val (islandLabels, islands) = islandsOf(tables, rows, columns)
    val map = WalkableMap(rows, columns, walkable, clearance, stepCost, islandLabels, islands, emptyList())
    return map to floorHalls
}

/**
 * Splits booths into separate floor plans whenever a wide horizontal gap with no booths
 * separates them (such as South 4F above West 4F).
 */
internal fun corporateFloors(rects: List<RouteRect>): List<OpenEndRange<Double>> {
    val sorted = rects.sortedBy { it.minY }
    val first = sorted.firstOrNull() ?: return emptyList()
    val floors = mutableListOf<OpenEndRange<Double>>()
    var start = 0.0
    var bottom = first.maxY
    for (rect in sorted.drop(1)) {
        if (rect.minY - bottom > 150.0) {
            val divider = (bottom + rect.minY) / 2
            floors.add(start..<divider)
            start = divider
        }
        bottom = max(bottom, rect.maxY)
    }
    floors.add(start..<Double.POSITIVE_INFINITY)
    return floors
}

internal val CorporateLayout.routeRect: RouteRect
    get() = RouteRect(left.toDouble(), top.toDouble(), width.toDouble(), height.toDouble())

private fun corporateFloorName(tables: List<RouteTable>): String {
    val numbers = tables.mapNotNull { it.blockName.toIntOrNull() }
    val southCount = numbers.count { it in 2000..2999 }
    val westCount = numbers.count { it in 1000..1999 }
    return when {
        southCount > westCount && southCount > 0 -> "南4F"
        westCount > southCount && westCount > 0 -> "西4F"
        else -> ""
    }
}
