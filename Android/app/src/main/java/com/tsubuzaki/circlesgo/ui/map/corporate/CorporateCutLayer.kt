package com.tsubuzaki.circlesgo.ui.map.corporate

import android.graphics.Bitmap
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.database.tables.CorporateLayout
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
fun CorporateCutLayer(
    layouts: List<CorporateLayout>,
    database: CorporateDatabase,
    canvasWidth: Dp,
    canvasHeight: Dp
) {
    var cuts by remember { mutableStateOf<Map<Int, Bitmap>>(emptyMap()) }

    LaunchedEffect(layouts) {
        cuts = withContext(Dispatchers.IO) {
            layouts.filter { it.isCut }.map { it.boothID }.distinct()
                .mapNotNull { id -> database.cutImage(id)?.let { id to it } }
                .toMap()
        }
    }

    Canvas(modifier = Modifier.size(canvasWidth, canvasHeight)) {
        for (layout in layouts) {
            if (!layout.isCut) continue
            val cut = cuts[layout.boothID] ?: continue
            drawImage(
                image = cut.asImageBitmap(),
                dstOffset = IntOffset((layout.left * density).toInt(), (layout.top * density).toInt()),
                dstSize = IntSize((layout.width * density).toInt(), (layout.height * density).toInt())
            )
        }
    }
}
