package com.tsubuzaki.circlesgo.data.local

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Log
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import java.io.File
import java.util.UUID

class AttachmentsCache(context: Context) {

    companion object {
        private const val TAG = "AttachmentsCache"
    }

    private val baseDir = File(context.filesDir, "attachments")

    private val _version = MutableStateFlow(0)
    val version: StateFlow<Int> = _version

    private fun dir(eventNumber: Int, circleID: Int): File {
        return File(baseDir, "$eventNumber/$circleID")
    }

    fun attachments(eventNumber: Int, circleID: Int): List<File> {
        val files = dir(eventNumber, circleID).listFiles() ?: return emptyList()
        return files.filter { it.isFile }.sortedBy { it.name }
    }

    fun clearAll() {
        baseDir.deleteRecursively()
        _version.value += 1
    }

    /** Decodes a photo sampled down to at most twice [maxDimension] pixels on its long edge. */
    fun load(file: File, maxDimension: Int = 512): Bitmap? {
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.path, bounds)
            var sample = 1
            while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= maxDimension) sample *= 2
            BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = sample })
        } catch (e: Exception) {
            null
        }
    }

    fun add(eventNumber: Int, circleID: Int, bitmap: Bitmap) {
        val directory = dir(eventNumber, circleID)
        directory.mkdirs()
        val file = File(directory, "${System.currentTimeMillis()}-${UUID.randomUUID()}.jpg")
        runCatching {
            file.outputStream().use { stream ->
                check(bitmap.compress(Bitmap.CompressFormat.JPEG, 80, stream))
            }
        }.onFailure { file.delete() }.getOrThrow()
        _version.value += 1
    }

    fun delete(file: File) {
        if (!file.delete() && file.exists()) {
            Log.w(TAG, "Failed to delete attachment: ${file.name}")
        }
        _version.value += 1
    }
}
