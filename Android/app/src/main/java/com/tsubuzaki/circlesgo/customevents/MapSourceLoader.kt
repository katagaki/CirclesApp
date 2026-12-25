package com.tsubuzaki.circlesgo.customevents

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

object MapSourceLoader {

    private const val MAX_RENDER_SIDE = 2400

    suspend fun loadPages(context: Context, uri: Uri): List<Bitmap> = withContext(Dispatchers.IO) {
        val mime = context.contentResolver.getType(uri).orEmpty()
        val isPdf = mime.equals("application/pdf", ignoreCase = true) ||
            uri.lastPathSegment?.endsWith(".pdf", ignoreCase = true) == true

        if (isPdf) {
            renderPdfPages(context, uri)
        } else {
            decodeImage(context, uri)?.let { listOf(it) } ?: emptyList()
        }
    }

    private fun renderPdfPages(context: Context, uri: Uri): List<Bitmap> {
        val pfd = context.contentResolver.openFileDescriptor(uri, "r") ?: return emptyList()
        val bitmaps = mutableListOf<Bitmap>()
        pfd.use { descriptor ->
            PdfRenderer(descriptor).use { renderer ->
                val count = min(renderer.pageCount, 20)
                for (i in 0 until count) {
                    renderer.openPage(i).use { page ->
                        val maxSide = max(page.width, page.height).coerceAtLeast(1)
                        val scale = min(3f, MAX_RENDER_SIDE.toFloat() / maxSide)
                        val width = max(1, (page.width * scale).roundToInt())
                        val height = max(1, (page.height * scale).roundToInt())
                        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                        Canvas(bitmap).drawColor(Color.WHITE)
                        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        bitmaps.add(bitmap)
                    }
                }
            }
        }
        return bitmaps
    }

    private fun decodeImage(context: Context, uri: Uri): Bitmap? {
        return context.contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream)
        }
    }
}
