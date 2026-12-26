package com.tsubuzaki.circlesgo.customevents

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.ParcelFileDescriptor
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.InputStream
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** A PDF or image of a map. Pages are drawn one at a time, so only the one in use is in memory. */
class MapSource private constructor(
    private val isPdf: Boolean,
    private val openStream: () -> InputStream?,
    private val openDescriptor: () -> ParcelFileDescriptor?
) {
    suspend fun pageCount(): Int = reading {
        if (isPdf) {
            openDescriptor()!!.use { file -> PdfRenderer(file).use { min(it.pageCount, MAX_PAGES) } }
        } else {
            BoundedImage.size(openStream)!!
            1
        }
    }

    suspend fun page(index: Int): Bitmap = reading {
        if (isPdf) {
            openDescriptor()!!.use { file -> PdfRenderer(file).use { render(it, index) } }
        } else {
            BoundedImage.decode(CustomMapGeometry.MAX_SIDE, openStream)!!
        }
    }

    private fun render(renderer: PdfRenderer, index: Int): Bitmap = renderer.openPage(index).use { page ->
        val longest = max(page.width, page.height).coerceAtLeast(1)
        val scale = min(3f, MAX_RENDER_SIDE.toFloat() / longest)
        val bitmap = Bitmap.createBitmap(
            max(1, (page.width * scale).roundToInt()),
            max(1, (page.height * scale).roundToInt()),
            Bitmap.Config.ARGB_8888
        )
        Canvas(bitmap).drawColor(Color.WHITE)
        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
        bitmap
    }

    private suspend fun <T> reading(block: () -> T): T = withContext(Dispatchers.IO) {
        try {
            block()
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            throw CustomEventException(Reason.UNREADABLE, e)
        }
    }

    companion object {
        private const val MAX_RENDER_SIDE = 2400
        private const val MAX_PAGES = 48

        fun from(context: Context, uri: Uri): MapSource {
            val resolver = context.applicationContext.contentResolver
            val isPdf = resolver.getType(uri).equals("application/pdf", ignoreCase = true) ||
                uri.lastPathSegment?.endsWith(".pdf", ignoreCase = true) == true
            return MapSource(isPdf, { resolver.openInputStream(uri) }, { resolver.openFileDescriptor(uri, "r") })
        }

        fun image(file: File): MapSource = MapSource(false, { file.inputStream() }, { null })
    }
}
