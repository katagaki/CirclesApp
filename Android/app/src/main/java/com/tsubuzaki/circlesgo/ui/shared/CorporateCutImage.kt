package com.tsubuzaki.circlesgo.ui.shared

import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceIn
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
fun CorporateCutImage(
    boothID: Int,
    database: CorporateDatabase,
    modifier: Modifier = Modifier,
    favoriteColor: WebCatalogColor? = null,
    isVisited: Boolean = false,
    showStatus: Boolean = false
) {
    var cut by remember(boothID) { mutableStateOf<Bitmap?>(database.cachedCutImage(boothID)) }
    LaunchedEffect(boothID) {
        if (cut == null) cut = withContext(Dispatchers.IO) { database.cutImage(boothID) }
    }

    BoxWithConstraints(modifier = modifier.background(Color.White)) {
        cut?.let {
            Image(
                bitmap = it.asImageBitmap(),
                contentDescription = null,
                contentScale = ContentScale.Fit,
                modifier = Modifier.fillMaxSize()
            )
        }
        if (showStatus && (favoriteColor != null || isVisited)) {
            val base: Dp = if (maxWidth < maxHeight) maxWidth else maxHeight
            CorporateStatusSquare(
                color = favoriteColor,
                isVisited = isVisited,
                size = (base * 0.2f).coerceIn(14.dp, 32.dp),
                modifier = Modifier
                    .align(Alignment.TopStart)
                    .padding(base * 0.05f)
            )
        }
    }
}
