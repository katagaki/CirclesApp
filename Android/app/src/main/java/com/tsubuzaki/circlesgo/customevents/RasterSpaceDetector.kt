package com.tsubuzaki.circlesgo.customevents

import android.graphics.Bitmap
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

enum class MapImportKind {
    DOUJIN_BOOTHS,
    GENERAL_AREAS
}

data class MapDetectionResult(
    val areas: List<MapArea>,
    val modalSpaceSize: Int
)

object RasterSpaceDetector {

    private const val MAX_ANALYSIS_SIDE = 1200

    suspend fun detect(bitmap: Bitmap, kind: MapImportKind): MapDetectionResult =
        withContext(Dispatchers.Default) {
            val srcW = bitmap.width
            val srcH = bitmap.height
            if (srcW < 32 || srcH < 32) {
                return@withContext MapDetectionResult(emptyList(), 40)
            }

            val maxSide = max(srcW, srcH)
            val scale = if (maxSide > MAX_ANALYSIS_SIDE) MAX_ANALYSIS_SIDE.toFloat() / maxSide else 1f
            val w = max(1, (srcW * scale).roundToInt())
            val h = max(1, (srcH * scale).roundToInt())

            val working = if (w != srcW || h != srcH) {
                Bitmap.createScaledBitmap(bitmap, w, h, true)
            } else {
                bitmap
            }
            val pixels = IntArray(w * h)
            working.getPixels(pixels, 0, w, 0, 0, w, h)
            if (working !== bitmap) working.recycle()

            // Binarize: true = light interior, false = dark border line
            val isLight = BooleanArray(w * h)
            for (i in pixels.indices) {
                val p = pixels[i]
                val r = (p ushr 16) and 0xFF
                val g = (p ushr 8) and 0xFF
                val b = p and 0xFF
                val luma = (r * 77 + g * 150 + b * 29) ushr 8
                isLight[i] = luma >= 185
            }

            val visited = BooleanArray(w * h)
            val queue = IntArray(w * h)
            val rawBoxes = mutableListOf<RawBox>()

            val minSide = if (kind == MapImportKind.DOUJIN_BOOTHS) 8 else 20
            val maxArea = (w * h * 0.25f).toInt()

            for (startY in 1 until h - 1) {
                val rowOffset = startY * w
                for (startX in 1 until w - 1) {
                    val startIdx = rowOffset + startX
                    if (!isLight[startIdx] || visited[startIdx]) continue

                    var head = 0
                    var tail = 0
                    queue[tail++] = startIdx
                    visited[startIdx] = true

                    var minX = startX
                    var maxX = startX
                    var minY = startY
                    var maxY = startY
                    var count = 0
                    var touchesEdge = false

                    while (head < tail) {
                        val idx = queue[head++]
                        val cx = idx % w
                        val cy = idx / w
                        count++
                        if (cx < minX) minX = cx
                        if (cx > maxX) maxX = cx
                        if (cy < minY) minY = cy
                        if (cy > maxY) maxY = cy
                        if (cx == 0 || cy == 0 || cx == w - 1 || cy == h - 1) {
                            touchesEdge = true
                        }

                        if (cx > 0) {
                            val n = idx - 1
                            if (isLight[n] && !visited[n]) {
                                visited[n] = true
                                queue[tail++] = n
                            }
                        }
                        if (cx < w - 1) {
                            val n = idx + 1
                            if (isLight[n] && !visited[n]) {
                                visited[n] = true
                                queue[tail++] = n
                            }
                        }
                        if (cy > 0) {
                            val n = idx - w
                            if (isLight[n] && !visited[n]) {
                                visited[n] = true
                                queue[tail++] = n
                            }
                        }
                        if (cy < h - 1) {
                            val n = idx + w
                            if (isLight[n] && !visited[n]) {
                                visited[n] = true
                                queue[tail++] = n
                            }
                        }
                    }

                    if (touchesEdge || count > maxArea) continue
                    val bw = maxX - minX + 1
                    val bh = maxY - minY + 1
                    if (bw < minSide || bh < minSide) continue
                    val rectArea = bw * bh
                    val fill = count.toFloat() / rectArea.toFloat()
                    if (fill < 0.65f) continue

                    rawBoxes.add(RawBox(minX, minY, bw, bh))
                }
            }

            if (rawBoxes.isEmpty()) {
                return@withContext MapDetectionResult(emptyList(), 40)
            }

            val invScale = 1f / scale
            when (kind) {
                MapImportKind.DOUJIN_BOOTHS -> buildDoujinAreas(rawBoxes, invScale)
                MapImportKind.GENERAL_AREAS -> buildGeneralAreas(rawBoxes, invScale)
            }
        }

    private fun buildDoujinAreas(boxes: List<RawBox>, invScale: Float): MapDetectionResult {
        val squareish = boxes.filter { box ->
            val ratio = box.w.toFloat() / box.h.toFloat()
            ratio in 0.55f..1.85f
        }
        if (squareish.isEmpty()) return MapDetectionResult(emptyList(), 40)

        // Histogram modal cell side length (2px bins)
        val bins = mutableMapOf<Int, Int>()
        for (box in squareish) {
            val side = ((box.w + box.h) * 0.5f).roundToInt()
            val bin = (side / 2) * 2
            bins[bin] = (bins[bin] ?: 0) + 1
        }
        val modalSide = bins.maxByOrNull { it.value }?.key?.coerceAtLeast(10) ?: 24
        val low = (modalSide * 0.65f).roundToInt()
        val high = (modalSide * 1.45f).roundToInt()

        val matched = squareish.filter { it.w in low..high && it.h in low..high }
        if (matched.isEmpty()) return MapDetectionResult(emptyList(), max(16, (modalSide * invScale).roundToInt()))

        val sorted = rows(matched, modalSide * 0.6f).flatMap { row -> row.sortedBy { it.x } }

        val areas = sorted.mapIndexed { idx, box ->
            val rect = MapRect(
                x = box.x * invScale,
                y = box.y * invScale,
                width = box.w * invScale,
                height = box.h * invScale
            )
            MapArea(
                rect = rect,
                code = formatSpaceCode("A", idx + 1),
                isUncertain = true
            )
        }
        return MapDetectionResult(
            areas = areas,
            modalSpaceSize = max(16, (modalSide * invScale).roundToInt())
        )
    }

    /** Groups boxes into rows, each measured from its highest box so a drifting row stays in one piece. */
    private fun rows(boxes: List<RawBox>, tolerance: Float): List<List<RawBox>> {
        val rows = mutableListOf<MutableList<RawBox>>()
        for (box in boxes.sortedWith(compareBy({ it.y }, { it.x }))) {
            val row = rows.lastOrNull()
            if (row == null || box.y - row.first().y > tolerance) rows.add(mutableListOf(box)) else row.add(box)
        }
        return rows
    }

    private fun buildGeneralAreas(boxes: List<RawBox>, invScale: Float): MapDetectionResult {
        val candidates = boxes.filter { box ->
            val ratio = box.w.toFloat() / box.h.toFloat()
            ratio in 0.2f..5.0f
        }.sortedWith(compareBy<RawBox> { it.y }.thenBy { it.x })

        val kept = mutableListOf<RawBox>()
        for (box in candidates) {
            val isDuplicate = kept.any { existing ->
                abs(existing.x - box.x) < 6 && abs(existing.y - box.y) < 6 &&
                    abs(existing.w - box.w) < 6 && abs(existing.h - box.h) < 6
            }
            if (!isDuplicate) kept.add(box)
        }

        val areas = kept.take(500).mapIndexed { idx, box ->
            MapArea(
                rect = MapRect(
                    x = box.x * invScale,
                    y = box.y * invScale,
                    width = box.w * invScale,
                    height = box.h * invScale
                ),
                code = "",
                name = "Area ${idx + 1}",
                isUncertain = true
            )
        }
        val medianSide = if (kept.isNotEmpty()) {
            val sides = kept.map { min(it.w, it.h) }.sorted()
            max(20, (sides[sides.size / 2] * invScale).roundToInt())
        } else {
            40
        }
        return MapDetectionResult(areas = areas, modalSpaceSize = medianSide)
    }

    private data class RawBox(val x: Int, val y: Int, val w: Int, val h: Int)
}
