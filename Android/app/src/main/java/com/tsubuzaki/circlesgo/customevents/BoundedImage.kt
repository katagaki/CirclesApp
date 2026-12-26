package com.tsubuzaki.circlesgo.customevents

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import java.io.InputStream
import kotlin.math.max

/** Decodes images from outside the app without letting their size decide how much memory is used. */
object BoundedImage {

    private const val MAX_SOURCE_SIDE = 30_000

    fun size(open: () -> InputStream?): Pair<Int, Int>? {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        val stream = open() ?: return null
        stream.use { BitmapFactory.decodeStream(it, null, options) }
        return if (options.outWidth > 0 && options.outHeight > 0) options.outWidth to options.outHeight else null
    }

    fun decode(maxSide: Int, open: () -> InputStream?): Bitmap? {
        val (width, height) = size(open) ?: return null
        if (max(width, height) > MAX_SOURCE_SIDE) return null
        val options = BitmapFactory.Options().apply { inSampleSize = sampleSize(max(width, height), maxSide) }
        val decoded = open()?.use { BitmapFactory.decodeStream(it, null, options) } ?: return null
        val (targetWidth, targetHeight) = CustomMapGeometry.outputSize(width, height, maxSide)
        if (decoded.width <= targetWidth && decoded.height <= targetHeight) return decoded
        return Bitmap.createScaledBitmap(decoded, targetWidth, targetHeight, true).also {
            if (it !== decoded) decoded.recycle()
        }
    }

    private fun sampleSize(side: Int, maxSide: Int): Int {
        var sample = 1
        while (side / (sample * 2) >= maxSide) sample *= 2
        return sample
    }
}
