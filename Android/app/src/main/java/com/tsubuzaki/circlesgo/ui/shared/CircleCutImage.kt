package com.tsubuzaki.circlesgo.ui.shared

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.OnlineState
import com.tsubuzaki.circlesgo.api.catalog.UserFavorites
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogAPI
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.GridDisplayMode
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
fun CircleCutImage(
    circle: ComiketCircle,
    database: CatalogDatabase,
    favorites: FavoritesState,
    displayMode: GridDisplayMode = GridDisplayMode.MEDIUM,
    showSpaceName: Boolean = false,
    showDay: Boolean = false,
    isPrivacyMode: Boolean = false,
    showWebCuts: Boolean = false
) {
    val authenticator = LocalAuthenticator.current
    val webCutImageCache = LocalWebCutImageCache.current
    val onlineState by authenticator.onlineState.collectAsState()
    val authToken by authenticator.token.collectAsState()

    val isUsingWithoutAccount by authenticator.isUsingWithoutAccount.collectAsState()

    // Web cuts require a signed-in session; demo mode always uses bundled cuts
    @Suppress("NAME_SHADOWING")
    val showWebCuts = showWebCuts && !LocalDemoMode.current && !isUsingWithoutAccount

    // Load catalog image from database (always needed as fallback)
    // State must be keyed on circle.id so a reused composable slot
    // doesn't keep showing the previous circle's cut
    var catalogImageBitmap by remember(circle.id) {
        mutableStateOf(database.cachedCircleImage(circle.id)?.asImageBitmap())
    }
    var hasLoadedCatalogImage by remember(circle.id) {
        mutableStateOf(catalogImageBitmap != null)
    }
    LaunchedEffect(circle.id) {
        if (catalogImageBitmap == null) {
            catalogImageBitmap = withContext(Dispatchers.IO) {
                database.circleImage(circle.id)?.asImageBitmap()
            }
            hasLoadedCatalogImage = true
        }
    }

    var webCutImageBitmap by remember(circle.id, showWebCuts) {
        mutableStateOf(if (showWebCuts) webCutImageCache.getMemoryCached(circle.id)?.asImageBitmap() else null)
    }
    LaunchedEffect(circle.id, showWebCuts) {
        if (!showWebCuts) return@LaunchedEffect
        if (webCutImageBitmap != null) return@LaunchedEffect

        val cached = withContext(Dispatchers.IO) {
            webCutImageCache.getCached(circle.id)?.asImageBitmap()
        }
        if (cached != null) {
            webCutImageBitmap = cached
            return@LaunchedEffect
        }

        if (webCutImageCache.isFetched(circle.id)) return@LaunchedEffect

        if (onlineState != OnlineState.ONLINE) return@LaunchedEffect
        val token = authToken ?: return@LaunchedEffect
        val webCatalogID = circle.extendedInformation?.webCatalogID ?: return@LaunchedEffect

        val circleResponse = WebCatalogAPI.circle(webCatalogID, token)
        val cutWebURL = circleResponse?.response?.circle?.cutWebURL
        if (cutWebURL != null && cutWebURL.isNotEmpty()) {
            val bitmap = webCutImageCache.download(circle.id, cutWebURL)
            if (bitmap != null) {
                webCutImageBitmap = bitmap.asImageBitmap()
            }
        }
    }

    val imageBitmap = if (showWebCuts) webCutImageBitmap ?: catalogImageBitmap else catalogImageBitmap

    val wcIDMappedItems by favorites.wcIDMappedItems.collectAsState()

    Box(
        modifier = Modifier.aspectRatio(180f / 256f),
        contentAlignment = Alignment.Center
    ) {
        val currentBitmap = imageBitmap
        if (currentBitmap != null) {
            Image(
                bitmap = currentBitmap,
                contentDescription = circle.circleName,
                contentScale = ContentScale.Fit,
                modifier = Modifier
                    .fillMaxSize()
                    .then(
                        if (isPrivacyMode) Modifier.blur(16.dp) else Modifier
                    )
            )
        } else if (hasLoadedCatalogImage) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(MaterialTheme.colorScheme.surfaceContainerHigh)
                    .padding(6.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = circle.circleName,
                    style = MaterialTheme.typography.labelSmall.copy(
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Medium
                    ),
                    color = MaterialTheme.colorScheme.onSurface,
                    textAlign = TextAlign.Center,
                    maxLines = 4,
                    overflow = TextOverflow.Ellipsis
                )
            }
        } else {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.3f)),
                contentAlignment = Alignment.Center
            ) {
                CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
            }
        }

        if (currentBitmap != null || hasLoadedCatalogImage) {
            val favoriteItem: UserFavorites.Response.FavoriteItem? = remember(
                circle.extendedInformation?.webCatalogID, wcIDMappedItems
            ) {
                circle.extendedInformation?.webCatalogID?.let { wcID ->
                    wcIDMappedItems?.get(wcID)
                }
            }
            val favoriteColor = favoriteItem?.let {
                WebCatalogColor.fromValue(it.favorite.color)
            }

            val visitsState = LocalVisitsState.current
            val events = LocalEvents.current
            val isVisited = if (visitsState != null && events != null) {
                val visits by visitsState.visits.collectAsState()
                visits.any {
                    it.circleID == circle.id && it.eventNumber == events.displayedEventNumber
                }
            } else {
                false
            }

            if (favoriteColor != null || isVisited) {
                Canvas(
                    modifier = Modifier
                        .fillMaxSize()
                        .aspectRatio(180f / 256f)
                ) {
                    if (favoriteColor != null) {
                        val squareSize = 0.23f * size.width
                        val squareOffset = 0.03f * size.width
                        drawRect(
                            color = favoriteColor.backgroundColor(),
                            topLeft = Offset(squareOffset, squareOffset),
                            size = Size(squareSize, squareSize)
                        )
                    }
                    if (isVisited) {
                        val checkmarkSize = 0.20f * size.width
                        val checkmarkOffset = 0.045f * size.width
                        val checkmarkColor = favoriteColor?.foregroundColor()
                            ?: Color.Black.copy(alpha = 0.9f)
                        val path = Path().apply {
                            moveTo(
                                checkmarkOffset + checkmarkSize * 0.05f,
                                checkmarkOffset + checkmarkSize * 0.55f
                            )
                            lineTo(
                                checkmarkOffset + checkmarkSize * 0.38f,
                                checkmarkOffset + checkmarkSize * 0.90f
                            )
                            lineTo(
                                checkmarkOffset + checkmarkSize * 0.95f,
                                checkmarkOffset + checkmarkSize * 0.12f
                            )
                        }
                        drawPath(
                            path = path,
                            color = checkmarkColor,
                            style = Stroke(
                                width = checkmarkSize * 0.18f,
                                cap = StrokeCap.Round,
                                join = StrokeJoin.Round
                            )
                        )
                    }
                }
            }
        }

        if (showSpaceName || showDay) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(2.dp),
                contentAlignment = Alignment.BottomEnd
            ) {
                androidx.compose.foundation.layout.Column(
                    horizontalAlignment = Alignment.End,
                    verticalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(2.dp)
                ) {
                    if (showDay) {
                        CircleBlockPill(
                            text = stringResource(R.string.day_format, circle.day),
                            size = if (displayMode == GridDisplayMode.SMALL) CircleBlockPillSize.TINY else CircleBlockPillSize.SMALL
                        )
                    }
                    if (showSpaceName) {
                        circle.spaceName()?.let { spaceName ->
                            CircleBlockPill(
                                text = spaceName,
                                size = if (displayMode == GridDisplayMode.SMALL) CircleBlockPillSize.TINY else CircleBlockPillSize.SMALL
                            )
                        }
                    }
                }
            }
        }
    }
}
