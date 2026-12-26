package com.tsubuzaki.circlesgo.customevents.sharing

import android.graphics.Bitmap
import android.util.Base64
import kotlin.math.sqrt

class MapFingerprint private constructor(private val values: ByteArray) {

    val encoded: String
        get() = Base64.encodeToString(values, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)

    fun similarity(other: MapFingerprint): Double {
        val count = values.size.toDouble()
        var mean = 0.0
        var otherMean = 0.0
        for (i in values.indices) {
            mean += (values[i].toInt() and 0xFF)
            otherMean += (other.values[i].toInt() and 0xFF)
        }
        mean /= count
        otherMean /= count

        var product = 0.0
        var square = 0.0
        var otherSquare = 0.0
        for (i in values.indices) {
            val lhs = (values[i].toInt() and 0xFF) - mean
            val rhs = (other.values[i].toInt() and 0xFF) - otherMean
            product += lhs * rhs
            square += lhs * lhs
            otherSquare += rhs * rhs
        }
        val scale = sqrt(square * otherSquare)
        return if (scale > 0.0) product / scale else 0.0
    }

    companion object {
        const val SIDE = 16
        const val SAMPLE_SIDE = 256
        const val MINIMUM_SIMILARITY = 0.985

        fun fromBitmap(bitmap: Bitmap): MapFingerprint {
            val scaled = Bitmap.createScaledBitmap(bitmap, SAMPLE_SIDE, SAMPLE_SIDE, true)
            val pixels = IntArray(SAMPLE_SIDE * SAMPLE_SIDE)
            scaled.getPixels(pixels, 0, SAMPLE_SIDE, 0, 0, SAMPLE_SIDE, SAMPLE_SIDE)
            if (scaled !== bitmap) scaled.recycle()

            val block = SAMPLE_SIDE / SIDE
            val blockArea = block * block
            val values = ByteArray(SIDE * SIDE)
            for (row in 0 until SIDE) {
                for (col in 0 until SIDE) {
                    var sum = 0
                    for (pr in row * block until (row + 1) * block) {
                        val rowOffset = pr * SAMPLE_SIDE
                        for (pc in col * block until (col + 1) * block) {
                            val p = pixels[rowOffset + pc]
                            val r = (p ushr 16) and 0xFF
                            val g = (p ushr 8) and 0xFF
                            val b = p and 0xFF
                            sum += (r * 77 + g * 150 + b * 29) ushr 8
                        }
                    }
                    values[row * SIDE + col] = (sum / blockArea).toByte()
                }
            }
            return MapFingerprint(values)
        }

        fun decode(encoded: String): MapFingerprint? {
            val bytes = runCatching {
                Base64.decode(encoded, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
            }.getOrNull() ?: return null
            if (bytes.size != SIDE * SIDE) return null
            return MapFingerprint(bytes)
        }
    }
}
