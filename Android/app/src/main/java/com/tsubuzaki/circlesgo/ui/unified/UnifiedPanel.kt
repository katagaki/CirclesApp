package com.tsubuzaki.circlesgo.ui.unified

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.SecondaryTabRow
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.layout
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.Dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.catalog.FavoritesAPI
import com.tsubuzaki.circlesgo.auth.Authenticator
import com.tsubuzaki.circlesgo.data.local.AttachmentsCache
import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.CatalogCache
import com.tsubuzaki.circlesgo.state.Events
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.UnifiedPath
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.state.VisitsState
import com.tsubuzaki.circlesgo.ui.buys.BuysView
import com.tsubuzaki.circlesgo.ui.catalog.CatalogView
import com.tsubuzaki.circlesgo.ui.circledetail.CircleDetailView
import com.tsubuzaki.circlesgo.ui.favorites.FavoritesView
import com.tsubuzaki.circlesgo.ui.navi.NaviView
import com.tsubuzaki.circlesgo.ui.route.RoutePriorityView
import com.tsubuzaki.circlesgo.ui.shared.LocalCorporate
import com.tsubuzaki.circlesgo.ui.shared.LocalNavigator
import com.tsubuzaki.circlesgo.ui.corporatedetail.CorporateDetailView
import com.tsubuzaki.circlesgo.ui.corporate.CorporateCatalogView
import com.tsubuzaki.circlesgo.ui.corporate.CorporateFavoritesView

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun UnifiedPanel(
    unifier: Unifier,
    database: CatalogDatabase,
    favorites: FavoritesState,
    selections: UserSelections,
    mapper: Mapper,
    catalogCache: CatalogCache,
    favoritesAPI: FavoritesAPI,
    authenticator: Authenticator,
    events: Events,
    buysCache: BuysCache,
    visitsState: VisitsState,
    attachmentsCache: AttachmentsCache,
    /** Visible height of the sheet, forwarded to pages that pin content
     *  to their bottom edge. */
    visibleHeight: Dp? = null,
    /** True while the sheet is collapsed to its minimal height, where only
     *  the tab row is visible. */
    isMinimized: Boolean = false,
    /** Called when an interaction in the minimal state should grow the sheet
     *  back to its standard height. */
    onRequestExpand: () -> Unit = {}
) {
    val currentPath by unifier.currentPath.collectAsState()
    val sheetPath by unifier.sheetPath.collectAsState()
    val selectedCircle by unifier.selectedCircle.collectAsState()
    val detailNavigationIDs by unifier.detailNavigationIDs.collectAsState()

    // Favorites only apply to the latest event, so hide the tab when
    // browsing an older Comiket
    val isActiveEventLatest by events.isActiveEventLatestFlow.collectAsState()
    val isCorporate by selections.isCorporate.collectAsState()
    val isFavoritesAvailable = isActiveEventLatest || isCorporate
    LaunchedEffect(isFavoritesAvailable) {
        if (!isFavoritesAvailable && currentPath == UnifiedPath.FAVORITES) {
            unifier.setCurrentPath(UnifiedPath.CIRCLES)
        }
    }

    val selectedBooth by unifier.selectedBooth.collectAsState()
    val corporate = LocalCorporate.current
    val isShowingCircleDetail =
        sheetPath.lastOrNull() == UnifiedPath.CIRCLE_DETAIL && selectedCircle != null
    val isShowingCorporateDetail =
        sheetPath.lastOrNull() == UnifiedPath.CORPORATE_DETAIL && selectedBooth != null && corporate != null
    val navigator = LocalNavigator.current

    val isShowingOverlay =
        isShowingCorporateDetail || isShowingCircleDetail || navigator?.priorityRequest != null
    val saveableStateHolder = rememberSaveableStateHolder()

    Box(
        modifier = Modifier
            .fillMaxSize()
    ) {
        val tabs = buildList {
            add(UnifiedPath.CIRCLES)
            if (isFavoritesAvailable) add(UnifiedPath.FAVORITES)
            add(UnifiedPath.BUYS)
            if (navigator != null) add(UnifiedPath.NAVI)
        }
        val selectedIndex = tabs.indexOf(currentPath).coerceAtLeast(0)

        // While the sheet sits below its expanded height the content is
        // measured against the full sheet height, which would push
        // vertically centred pages below the visible fold.
        // Kept in composition while detail overlays are shown so lists and
        // grids preserve their scroll position when navigating back.
        Column(
            modifier = (if (isShowingOverlay) {
                Modifier.layout { _, _ -> layout(0, 0) {} }
            } else {
                Modifier
            }).then(
                if (visibleHeight != null) {
                    Modifier
                        .fillMaxWidth()
                        .height(visibleHeight)
                } else {
                    Modifier.fillMaxSize()
                }
            )
        ) {
            SecondaryTabRow(
                selectedTabIndex = selectedIndex,
                containerColor = Color.Transparent
            ) {
                for (tab in tabs) {
                    Tab(
                        selected = currentPath == tab,
                        onClick = {
                            unifier.setCurrentPath(tab)
                            if (isMinimized) {
                                onRequestExpand()
                            }
                        },
                        text = {
                            Text(
                                stringResource(
                                    when (tab) {
                                        UnifiedPath.FAVORITES -> R.string.tab_favorites
                                        UnifiedPath.BUYS -> R.string.tab_buys
                                        UnifiedPath.NAVI -> R.string.tab_navi
                                        else -> if (isCorporate) R.string.corporate else R.string.tab_circles
                                    }
                                )
                            )
                        },
                    )
                }
            }

            val tabKey = "${(currentPath ?: UnifiedPath.CIRCLES).identifier}:$isCorporate"
            saveableStateHolder.SaveableStateProvider(tabKey) {
                when (currentPath) {
                    UnifiedPath.FAVORITES -> if (isCorporate && corporate != null) CorporateFavoritesView(
                        corporate = corporate,
                        database = database.corporate,
                        selections = selections,
                        unifier = unifier,
                        eventNumber = events.activeEventNumber
                    ) else FavoritesView(
                        database = database,
                        favorites = favorites,
                        selections = selections,
                        unifier = unifier,
                        favoritesAPI = favoritesAPI,
                        authenticator = authenticator
                    )

                    UnifiedPath.BUYS -> BuysView(
                        database = database,
                        buysCache = buysCache,
                        events = events,
                        selections = selections,
                        unifier = unifier
                    )

                    UnifiedPath.NAVI -> if (navigator != null) NaviView(
                        navigator = navigator,
                        database = database,
                        selections = selections,
                        favorites = favorites,
                        mapper = mapper,
                        unifier = unifier,
                        events = events,
                        buysCache = buysCache,
                        visitsState = visitsState
                    )

                    else -> if (isCorporate && corporate != null) CorporateCatalogView(
                        corporate = corporate,
                        database = database.corporate,
                        selections = selections,
                        unifier = unifier,
                        eventNumber = events.activeEventNumber
                    ) else CatalogView(
                        database = database,
                        selections = selections,
                        favorites = favorites,
                        unifier = unifier,
                        catalogCache = catalogCache
                    )
                }
            }
        }

        if (isShowingCorporateDetail) {
            CorporateDetailView(
                booth = selectedBooth!!,
                database = database,
                corporate = corporate!!,
                unifier = unifier,
                selections = selections,
                mapper = mapper,
                eventNumber = events.activeEventNumber,
                buysCache = buysCache,
                visibleHeight = visibleHeight
            )
        } else if (isShowingCircleDetail) {
            CircleDetailView(
                initialCircle = selectedCircle!!,
                database = database,
                favorites = favorites,
                unifier = unifier,
                favoritesAPI = favoritesAPI,
                authenticator = authenticator,
                selections = selections,
                visitsState = visitsState,
                buysCache = buysCache,
                events = events,
                mapper = mapper,
                attachmentsCache = attachmentsCache,
                navigationCircleIDs = detailNavigationIDs,
                visibleHeight = visibleHeight
            )
        } else if (navigator?.priorityRequest != null) {
            RoutePriorityView(navigator)
        }
    }
}
