package com.tsubuzaki.circlesgo.database

import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Log
import android.util.LruCache
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.database.tables.CorporateLayout
import com.tsubuzaki.circlesgo.database.tables.CorporateLink
import com.tsubuzaki.circlesgo.database.tables.CorporateMap
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import java.io.File

class CorporateDatabase(private val dataStoreDir: () -> File) {

    companion object {
        private const val TAG = "CorporateDatabase"

        fun fileName(eventNumber: Int): String = "webcatalog${eventNumber}Booth.db"
    }

    private var database: SQLiteDatabase? = null
    private var databaseFile: File? = null

    private val _loadCount = MutableStateFlow(0)
    val loadCount: StateFlow<Int> = _loadCount

    private val imageCache: LruCache<String, Bitmap> = object : LruCache<String, Bitmap>(
        (Runtime.getRuntime().maxMemory() / 1024 / 16).toInt()
    ) {
        override fun sizeOf(key: String, value: Bitmap): Int = value.byteCount / 1024
    }

    val hasData: Boolean get() = databaseFile != null

    fun file(eventNumber: Int): File = File(dataStoreDir(), fileName(eventNumber))

    private fun updateDateFile(eventNumber: Int): File =
        File(dataStoreDir(), "webcatalog${eventNumber}Booth.updatedate")

    fun updateDate(eventNumber: Int): String? =
        updateDateFile(eventNumber).takeIf { it.exists() }?.readText()

    fun setUpdateDate(eventNumber: Int, value: String) {
        updateDateFile(eventNumber).writeText(value)
    }

    fun forgetUpdateDate(eventNumber: Int) {
        updateDateFile(eventNumber).delete()
    }

    @Synchronized
    private fun connection(): SQLiteDatabase? {
        val file = databaseFile ?: return null
        if (database == null) {
            database = try {
                SQLiteDatabase.openDatabase(file.absolutePath, null, SQLiteDatabase.OPEN_READONLY)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to open corporate database", e)
                null
            }
        }
        return database
    }

    @Synchronized
    fun disconnect() {
        database?.close()
        database = null
    }

    fun prepare(eventNumber: Int) {
        disconnect()
        val file = file(eventNumber)
        databaseFile = if (file.exists()) file else null
        imageCache.evictAll()
        _loadCount.value += 1
    }

    fun attach(file: File) {
        disconnect()
        databaseFile = file
        imageCache.evictAll()
        _loadCount.value += 1
    }

    fun reset() {
        disconnect()
        databaseFile = null
        imageCache.evictAll()
        _loadCount.value += 1
    }

    fun delete(eventNumber: Int) {
        val target = file(eventNumber)
        if (databaseFile == target) reset()
        forgetUpdateDate(eventNumber)
        if (!target.delete() && target.exists()) {
            Log.w(TAG, "Failed to delete corporate database for event $eventNumber")
        }
    }

    fun booths(): List<CorporateBooth> = query(
        "SELECT * FROM ${CorporateBooth.TABLE_NAME} ORDER BY boothNo ASC"
    ) { CorporateBooth.fromCursor(it) }

    fun booth(id: Int): CorporateBooth? = query(
        "SELECT * FROM ${CorporateBooth.TABLE_NAME} WHERE boothId = ?", arrayOf(id.toString())
    ) { CorporateBooth.fromCursor(it) }.firstOrNull()

    fun links(boothID: Int): List<CorporateLink> = query(
        "SELECT * FROM ${CorporateLink.TABLE_NAME} WHERE boothId = ? ORDER BY displayOrder ASC",
        arrayOf(boothID.toString())
    ) { CorporateLink.fromCursor(it) }

    fun layouts(area: String): List<CorporateLayout> = query(
        "SELECT * FROM ${CorporateLayout.TABLE_NAME} WHERE area = ?", arrayOf(area)
    ) { CorporateLayout.fromCursor(it) }

    fun maps(): List<CorporateMap> = query(
        "SELECT comiketNo, area, scale, width, height FROM ${CorporateMap.TABLE_NAME} ORDER BY area ASC"
    ) { CorporateMap.fromCursor(it) }

    fun cachedCutImage(boothID: Int): Bitmap? = imageCache.get("cut:$boothID")

    fun cutImage(boothID: Int): Bitmap? = image(
        "cut:$boothID", "SELECT image FROM ComiketBoothImage WHERE boothId = ?", boothID.toString()
    )

    fun mapImage(area: String): Bitmap? = image(
        "map:$area", "SELECT image FROM ${CorporateMap.TABLE_NAME} WHERE area = ?", area
    )

    private fun image(key: String, sql: String, argument: String): Bitmap? {
        imageCache.get(key)?.let { return it }
        val bytes = query(sql, arrayOf(argument)) { cursor ->
            if (cursor.isNull(0)) null else cursor.getBlob(0)
        }.firstOrNull() ?: return null
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
        imageCache.put(key, bitmap)
        return bitmap
    }

    private fun <T> query(
        sql: String,
        arguments: Array<String>? = null,
        transform: (android.database.Cursor) -> T
    ): List<T> {
        val db = connection() ?: return emptyList()
        return try {
            db.rawQuery(sql, arguments).use { cursor ->
                buildList { while (cursor.moveToNext()) add(transform(cursor)) }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Corporate query failed: $sql", e)
            emptyList()
        }
    }
}
