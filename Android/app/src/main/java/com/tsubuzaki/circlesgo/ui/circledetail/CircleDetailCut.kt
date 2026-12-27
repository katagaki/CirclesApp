package com.tsubuzaki.circlesgo.ui.circledetail

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.ui.shared.CircleCutImage
import com.tsubuzaki.circlesgo.ui.shared.isCircleVisited
import kotlinx.coroutines.delay

@Composable
fun CircleDetailCut(
    circle: ComiketCircle,
    database: CatalogDatabase,
    favorites: FavoritesState,
    isPrivacyMode: Boolean,
    preferWeb: Boolean,
    canSwitch: Boolean,
    onVisit: () -> Unit
) = key(circle.id, canSwitch) {
    val pager = rememberPagerState(initialPage = if (canSwitch) 10_000 else 0) {
        if (canSwitch) 20_001 else 1
    }
    val haptics = LocalHapticFeedback.current
    val visited = isCircleVisited(circle.id)
    val action = stringResource(if (visited) R.string.mark_not_visited else R.string.mark_visited)
    var previousPage by remember { mutableStateOf(pager.settledPage) }
    var showLabel by remember { mutableStateOf(false) }

    LaunchedEffect(pager.isScrollInProgress, pager.settledPage) {
        showLabel = false
        if (pager.isScrollInProgress || previousPage == pager.settledPage) return@LaunchedEffect
        previousPage = pager.settledPage
        showLabel = true
        delay(1000)
        showLabel = false
    }

    HorizontalPager(
        state = pager,
        modifier = Modifier.size(120.dp, 172.dp),
        pageSpacing = 6.dp,
        userScrollEnabled = canSwitch
    ) { page ->
        val web = canSwitch && (preferWeb != (page % 2 == 1))
        var webDisplayed by remember { mutableStateOf(false) }
        Box(
            modifier = Modifier.fillMaxSize().clickable(onClickLabel = action, role = Role.Button) {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                onVisit()
            },
            contentAlignment = Alignment.Center
        ) {
            CircleCutImage(
                circle = circle,
                database = database,
                favorites = favorites,
                isPrivacyMode = isPrivacyMode,
                showWebCuts = web,
                onWebCutDisplayed = { webDisplayed = it }
            )
            AnimatedVisibility(
                visible = showLabel && page == pager.settledPage,
                modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = 8.dp),
                enter = EnterTransition.None,
                exit = fadeOut(tween(200))
            ) {
                Text(
                    stringResource(if (webDisplayed) R.string.cut_web else R.string.cut_catalog),
                    color = Color.White,
                    fontWeight = FontWeight.SemiBold,
                    style = MaterialTheme.typography.labelSmall.copy(
                        shadow = Shadow(Color.Black, Offset(0f, 2f), 5f)
                    )
                )
            }
        }
    }
}
