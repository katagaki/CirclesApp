package com.tsubuzaki.circlesgo.customevents

import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.Calendar
import kotlin.math.max
import kotlin.math.roundToInt

object CustomEventDatabaseBuilder {

    fun renderOpaquePng(bitmap: Bitmap, maxOutputSide: Int = 3600): Triple<ByteArray, Int, Int> {
        val srcW = bitmap.width
        val srcH = bitmap.height
        val maxSide = max(srcW, srcH)
        val scale = if (maxSide > maxOutputSide) maxOutputSide.toFloat() / maxSide else 1f
        val outW = max(1, (srcW * scale).roundToInt())
        val outH = max(1, (srcH * scale).roundToInt())

        val target = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(target)
        canvas.drawColor(Color.WHITE)
        val scaled = if (outW != srcW || outH != srcH) {
            Bitmap.createScaledBitmap(bitmap, outW, outH, true)
        } else {
            bitmap
        }
        canvas.drawBitmap(scaled, 0f, 0f, null)
        if (scaled !== bitmap) scaled.recycle()

        val out = ByteArrayOutputStream()
        target.compress(Bitmap.CompressFormat.PNG, 100, out)
        target.recycle()
        return Triple(out.toByteArray(), outW, outH)
    }

    fun writeTextDatabase(event: CustomEvent, outputFile: File) {
        val parent = outputFile.parentFile ?: return
        parent.mkdirs()
        val tempFile = File(parent, ".${outputFile.name}.tmp")
        if (tempFile.exists()) tempFile.delete()

        val db = SQLiteDatabase.openOrCreateDatabase(tempFile, null)
        try {
            db.execSQL(
                """
                CREATE TABLE ComiketInfoWC (
                    comiketNo INTEGER PRIMARY KEY,
                    comiketName TEXT,
                    cutSizeW INTEGER, cutSizeH INTEGER,
                    cutOriginX INTEGER, cutOriginY INTEGER,
                    cutOffsetX INTEGER, cutOffsetY INTEGER,
                    mapSizeW INTEGER, mapSizeH INTEGER,
                    mapOriginX INTEGER, mapOriginY INTEGER,
                    map2SizeW INTEGER, map2SizeH INTEGER,
                    map2OriginX INTEGER, map2OriginY INTEGER
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketDateWC (
                    comiketNo INTEGER,
                    id INTEGER PRIMARY KEY,
                    year INTEGER, month INTEGER, day INTEGER
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketMapWC (
                    comiketNo INTEGER,
                    id INTEGER PRIMARY KEY,
                    name TEXT,
                    filename TEXT,
                    x INTEGER, y INTEGER, w INTEGER, h INTEGER,
                    allFilename TEXT,
                    x2 INTEGER, y2 INTEGER, w2 INTEGER, h2 INTEGER,
                    rotate INTEGER
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketAreaWC (
                    comiketNo INTEGER,
                    id INTEGER PRIMARY KEY,
                    name TEXT,
                    simpleName TEXT,
                    mapId INTEGER,
                    x INTEGER, y INTEGER, w INTEGER, h INTEGER,
                    x2 INTEGER, y2 INTEGER, w2 INTEGER, h2 INTEGER,
                    allFilename TEXT
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketBlockWC (
                    comiketNo INTEGER,
                    id INTEGER PRIMARY KEY,
                    name TEXT,
                    areaId INTEGER
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketMappingWC (
                    comiketNo INTEGER,
                    blockId INTEGER,
                    mapId INTEGER
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketLayoutWC (
                    comiketNo INTEGER,
                    blockId INTEGER,
                    spaceNo INTEGER,
                    xpos INTEGER, ypos INTEGER,
                    xpos2 INTEGER, ypos2 INTEGER,
                    layout INTEGER,
                    mapId INTEGER,
                    hallId INTEGER
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketGenreWC (
                    comiketNo INTEGER,
                    id INTEGER PRIMARY KEY,
                    name TEXT,
                    code INTEGER,
                    day INTEGER
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketCircleWC (
                    comiketNo INTEGER,
                    id INTEGER PRIMARY KEY,
                    pageNo INTEGER, cutIndex INTEGER,
                    day INTEGER, blockId INTEGER,
                    spaceNo INTEGER, spaceNoSub INTEGER,
                    genreId INTEGER,
                    circleName TEXT, circleKana TEXT,
                    penName TEXT, bookName TEXT,
                    url TEXT, mailAddr TEXT,
                    description TEXT, memo TEXT,
                    updateId INTEGER, updateData TEXT,
                    circlems TEXT, rss TEXT, updateFlag INTEGER
                )
                """.trimIndent()
            )
            db.execSQL(
                """
                CREATE TABLE ComiketCircleExtend (
                    comiketNo INTEGER,
                    id INTEGER PRIMARY KEY,
                    WCId INTEGER,
                    twitterURL TEXT,
                    pixivURL TEXT,
                    CirclemsPortalURL TEXT
                )
                """.trimIndent()
            )
            db.execSQL("CREATE INDEX idx_layout_map ON ComiketLayoutWC(mapId)")
            db.execSQL("CREATE INDEX idx_circle_block_space_day ON ComiketCircleWC(blockId, spaceNo, day)")
            db.execSQL("CREATE INDEX idx_extend_wcid ON ComiketCircleExtend(WCId)")
            db.execSQL("CREATE INDEX idx_mapping_block ON ComiketMappingWC(blockId)")
            db.execSQL("CREATE INDEX idx_mapping_map ON ComiketMappingWC(mapId)")

            val eventNo = event.eventNumber
            val firstMap = event.maps.firstOrNull()
            val mapW = firstMap?.imageWidth ?: 2000
            val mapH = firstMap?.imageHeight ?: 2000

            db.beginTransaction()
            try {
                db.execSQL(
                    "INSERT INTO ComiketInfoWC VALUES (?, ?, 180, 256, 0, 0, 0, 0, ?, ?, 0, 0, ?, ?, 0, 0)",
                    arrayOf<Any>(eventNo, event.name, mapW, mapH, mapW, mapH)
                )

                val calendar = Calendar.getInstance()
                val days = if (event.days.isEmpty()) {
                    listOf(CustomDay(id = 1, label = "Day 1"))
                } else {
                    event.days.sortedBy { it.id }
                }

                for (day in days) {
                    calendar.timeInMillis = day.epochMillis
                    db.execSQL(
                        "INSERT INTO ComiketDateWC VALUES (?, ?, ?, ?, ?)",
                        arrayOf<Any>(
                            eventNo,
                            day.id,
                            calendar.get(Calendar.YEAR),
                            calendar.get(Calendar.MONTH) + 1,
                            calendar.get(Calendar.DAY_OF_MONTH)
                        )
                    )
                }

                val insertedBlocks = HashSet<Int>()
                for (map in event.maps) {
                    db.execSQL(
                        "INSERT INTO ComiketMapWC VALUES (?, ?, ?, ?, 0, 0, ?, ?, '', 0, 0, ?, ?, 0)",
                        arrayOf<Any>(
                            eventNo,
                            map.id,
                            map.hallName,
                            map.filename,
                            map.imageWidth,
                            map.imageHeight,
                            map.imageWidth,
                            map.imageHeight
                        )
                    )
                    db.execSQL(
                        "INSERT INTO ComiketAreaWC VALUES (?, ?, ?, ?, ?, 0, 0, ?, ?, 0, 0, ?, ?, '')",
                        arrayOf<Any>(
                            eventNo,
                            map.id,
                            map.hallName,
                            map.hallName,
                            map.id,
                            map.imageWidth,
                            map.imageHeight,
                            map.imageWidth,
                            map.imageHeight
                        )
                    )

                    val blocksInMap = ArrayList<Pair<Int, String>>()
                    for (space in map.spaces) {
                        if (insertedBlocks.add(space.blockID)) {
                            blocksInMap.add(space.blockID to space.blockName)
                        }
                        db.execSQL(
                            "INSERT INTO ComiketLayoutWC VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                            arrayOf<Any>(
                                eventNo,
                                space.blockID,
                                space.spaceNumber,
                                space.x,
                                space.y,
                                space.x,
                                space.y,
                                space.layoutTypeRaw,
                                map.id,
                                map.id
                            )
                        )
                    }

                    for ((blockID, blockName) in blocksInMap) {
                        db.execSQL(
                            "INSERT INTO ComiketBlockWC VALUES (?, ?, ?, ?)",
                            arrayOf<Any>(eventNo, blockID, blockName, map.id)
                        )
                        db.execSQL(
                            "INSERT INTO ComiketMappingWC VALUES (?, ?, ?)",
                            arrayOf<Any>(eventNo, blockID, map.id)
                        )
                    }
                }

                for (circle in event.circles) {
                    if (insertedBlocks.add(circle.blockID)) {
                        db.execSQL(
                            "INSERT INTO ComiketBlockWC VALUES (?, ?, ?, ?)",
                            arrayOf<Any>(eventNo, circle.blockID, circle.blockName, circle.mapID)
                        )
                        db.execSQL(
                            "INSERT INTO ComiketMappingWC VALUES (?, ?, ?)",
                            arrayOf<Any>(eventNo, circle.blockID, circle.mapID)
                        )
                    }

                    db.execSQL(
                        """
                        INSERT INTO ComiketCircleWC VALUES (
                            ?, ?, 0, 0, ?, ?, ?, ?, 0,
                            ?, '', ?, '', ?, '', ?, '', 0, '', '', '', 0
                        )
                        """.trimIndent(),
                        arrayOf<Any>(
                            eventNo,
                            circle.id,
                            circle.dayID,
                            circle.blockID,
                            circle.spaceNumber,
                            circle.spaceNumberSuffix,
                            circle.circleName,
                            circle.penName,
                            circle.urlString,
                            circle.descriptionText
                        )
                    )
                    db.execSQL(
                        "INSERT INTO ComiketCircleExtend VALUES (?, ?, ?, ?, ?, '')",
                        arrayOf<Any>(
                            eventNo,
                            circle.id,
                            circle.id,
                            circle.twitterURLString,
                            circle.pixivURLString
                        )
                    )
                }

                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        } finally {
            db.close()
        }

        if (outputFile.exists()) outputFile.delete()
        tempFile.renameTo(outputFile)
    }

    fun writeImageDatabase(
        event: CustomEvent,
        mapImagesDir: File,
        cutImagesDir: File,
        outputFile: File
    ) {
        val parent = outputFile.parentFile ?: return
        parent.mkdirs()
        val tempFile = File(parent, ".${outputFile.name}.tmp")
        if (tempFile.exists()) tempFile.delete()

        val db = SQLiteDatabase.openOrCreateDatabase(tempFile, null)
        try {
            db.execSQL("CREATE TABLE ComiketCommonImage (name TEXT PRIMARY KEY, image BLOB)")
            db.execSQL("CREATE TABLE ComiketCircleImage (id INTEGER PRIMARY KEY, cutImage BLOB)")

            db.beginTransaction()
            try {
                for (map in event.maps) {
                    val file = File(mapImagesDir, "${map.filename}.png")
                    if (file.exists()) {
                        val values = ContentValues().apply {
                            put("name", map.filename)
                            put("image", file.readBytes())
                        }
                        db.insertWithOnConflict("ComiketCommonImage", null, values, SQLiteDatabase.CONFLICT_REPLACE)
                    }
                }
                for (circle in event.circles) {
                    val cutName = circle.cutImageFilename ?: continue
                    val file = File(cutImagesDir, cutName)
                    if (file.exists()) {
                        val values = ContentValues().apply {
                            put("id", circle.id)
                            put("cutImage", file.readBytes())
                        }
                        db.insertWithOnConflict("ComiketCircleImage", null, values, SQLiteDatabase.CONFLICT_REPLACE)
                    }
                }
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        } finally {
            db.close()
        }

        if (outputFile.exists()) outputFile.delete()
        tempFile.renameTo(outputFile)
    }
}
