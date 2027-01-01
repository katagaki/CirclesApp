package com.tsubuzaki.circlesgo.state

import android.content.Context
import android.util.Log
import androidx.core.content.edit
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.OnlineState
import com.tsubuzaki.circlesgo.api.auth.OpenIDToken
import com.tsubuzaki.circlesgo.api.catalog.FavoritesAPI
import com.tsubuzaki.circlesgo.api.catalog.UserFavorites
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogCircle
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogDatabase
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogFavorite
import com.tsubuzaki.circlesgo.auth.Authenticator
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogEvent
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.CatalogDatabaseDownloader
import com.tsubuzaki.circlesgo.demo.DemoData
import com.tsubuzaki.circlesgo.api.catalog.UserAPI
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysHost
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext

class DataManager(
    private val context: Context,
    private val authenticator: Authenticator,
    private val database: CatalogDatabase,
    private val events: Events,
    private val selections: UserSelections,
    private val favorites: FavoritesState,
    private val unifier: Unifier,
    private val oasis: Oasis,
    private val favoritesAPI: FavoritesAPI,
    private val catalogCache: CatalogCache,
    private val demoState: DemoState
) {

    data class PendingCorporateDownload(
        val event: WebCatalogEvent.Response.Event,
        val info: WebCatalogDatabase
    )

    companion object {
        private const val TAG = "DataManager"
        private const val PREFS_NAME = "circles_prefs"
        private const val CORPORATE_PROMPT_DISMISSED_PREFIX = "Corporate.DismissedDownloadPrompt."
    }

    private val prefs by lazy { context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE) }

    private var pendingCorporateDownload: PendingCorporateDownload? = null

    private val _isCorporateDownloadPromptShowing = MutableStateFlow(false)
    val isCorporateDownloadPromptShowing: StateFlow<Boolean> = _isCorporateDownloadPromptShowing

    private val _isCorporateDownloadFailed = MutableStateFlow(false)
    val isCorporateDownloadFailed: StateFlow<Boolean> = _isCorporateDownloadFailed

    private val _isDataUpdateFailed = MutableStateFlow(false)
    val isDataUpdateFailed: StateFlow<Boolean> = _isDataUpdateFailed

    private val isReloading = MutableStateFlow(false)
    private var isReloadingData: Boolean
        get() = isReloading.value
        set(value) {
            isReloading.value = value
        }

    private fun hasDismissedCorporatePrompt(eventNumber: Int): Boolean =
        prefs.getBoolean("$CORPORATE_PROMPT_DISMISSED_PREFIX$eventNumber", false)

    private fun markCorporatePromptDismissed(eventNumber: Int) {
        prefs.edit { putBoolean("$CORPORATE_PROMPT_DISMISSED_PREFIX$eventNumber", true) }
    }

    suspend fun reloadData(
        shouldResetSelections: Boolean = false
    ) {
        if (isReloadingData) return
        isReloadingData = true

        try {
            pendingCorporateDownload = null
            _isCorporateDownloadPromptShowing.value = false
            _isCorporateDownloadFailed.value = false
            events.displayCatalog()
            database.useStoreDirectory(CatalogDatabase.DEFAULT_STORE)
            database.reset()
            unifier.hide()
            unifier.clearSheetContent()

            val authToken = authenticator.token.value ?: OpenIDToken()
            events.prepare(authToken)

            events.updateActiveEvent(authenticator.onlineState.value)
            val activeEvent = events.activeEvent.value
            val wasAlreadyDownloaded = activeEvent != null && database.isDownloaded(activeEvent)

            if (activeEvent != null) {
                if (!wasAlreadyDownloaded) {
                    oasis.open()
                    try {
                        loadDataFromDatabase(activeEvent, authToken)
                    } finally {
                        finishReload(shouldResetSelections = true)
                    }
                } else {
                    loadDataFromDatabase(activeEvent, authToken)
                    finishReload(shouldResetSelections = shouldResetSelections)
                }
            } else {
                finishReload(shouldResetSelections = shouldResetSelections)
            }
            refreshFromNetwork(authToken, wasAlreadyDownloaded)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to reload data", e)
            oasis.close()
            isReloadingData = false
        }
    }

    suspend fun refreshIdentity() {
        val authToken = authenticator.token.value ?: return
        if (authToken.accessToken.isEmpty()) return
        UserAPI.info(authToken)?.let { SharedBuysHost.sessionOrNull()?.rememberIdentity(it.pid, it.nickname) }
    }

    suspend fun updateData() {
        if (isReloadingData) return
        if (authenticator.onlineState.value != OnlineState.ONLINE) return
        val activeEvent = events.activeEvent.value ?: return
        isReloadingData = true
        _isDataUpdateFailed.value = false

        try {
            val authToken = authenticator.token.value ?: OpenIDToken()
            oasis.open()
            database.reset()
            unifier.clearSheetContent()
            val downloader = CatalogDatabaseDownloader(database)
            oasis.setHeaderText(context.getString(R.string.downloading))
            oasis.setBodyText(context.getString(R.string.downloading_text_database))
            val isReplaced = downloader.replaceEventData(
                activeEvent,
                authToken,
                updateTextProgress = { oasis.setProgress(it) },
                updateImageProgress = {
                    oasis.setBodyText(context.getString(R.string.downloading_image_database))
                    oasis.setProgress(it)
                }
            )

            if (!isReplaced) {
                if (database.isDownloaded(activeEvent)) loadDataFromDatabase(activeEvent, authToken)
                finishReload(shouldResetSelections = false)
                _isDataUpdateFailed.value = true
                return
            }

            oasis.setBodyText(context.getString(R.string.downloading_corporate_database))
            database.corporate.forgetUpdateDate(activeEvent.number)
            downloader.refreshCorporateDatabase(activeEvent, authToken) { oasis.setProgress(it) }
            oasis.setProgress(null)

            loadDataFromDatabase(activeEvent, authToken)
            finishReload(shouldResetSelections = true)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to update data", e)
            oasis.close()
            isReloadingData = false
            _isDataUpdateFailed.value = true
        }
    }

    fun dismissDataUpdateFailure() {
        _isDataUpdateFailed.value = false
    }

    suspend fun reloadCustomEvent(customEvents: CustomEventStore) {
        isReloading.first { !it }
        isReloadingData = true

        try {
            val event = customEvents.activeEvent
            events.displayCustomEvent(event?.eventNumber)
            database.reset()
            unifier.clearSheetContent()

            if (event == null || event.maps.isEmpty()) {
                selections.resetSelections()
                favorites.reset()
                catalogCache.invalidate()
                return
            }

            customEvents.ensureDatabasesExist(event)
            database.setTextDatabaseFile(customEvents.textDatabaseFile(event.eventNumber))
            database.setImageDatabaseFile(customEvents.imageDatabaseFile(event.eventNumber))

            val pendingMapId = customEvents.pendingMapId
            customEvents.pendingMapId = null

            val (dates, maps) = withContext(Dispatchers.IO) {
                database.loadCommonImages()
                database.loadCircleImages()
                database.dates() to database.maps()
            }

            val favoriteItems = event.circles.map { circle ->
                UserFavorites.Response.FavoriteItem(
                    circle = WebCatalogCircle(
                        webCatalogID = circle.id,
                        name = circle.circleName,
                        nameKana = "",
                        circlemsID = "",
                        cutURL = "",
                        cutBaseURL = "",
                        cutWebURL = "",
                        cutWebUpdateDate = "",
                        genre = "",
                        url = circle.urlString,
                        pixivURL = circle.pixivURLString,
                        twitterURL = circle.twitterURLString,
                        clipStudioURL = "",
                        niconicoURL = "",
                        tag = "",
                        circleDescription = circle.descriptionText,
                        onlineStores = emptyList(),
                        updateID = "",
                        updateDate = ""
                    ),
                    favorite = WebCatalogFavorite(
                        webCatalogID = circle.id,
                        circleName = circle.circleName,
                        color = circle.colorRawValue,
                        memo = circle.memo,
                        updateDate = ""
                    )
                )
            }
            favorites.setItems(favoriteItems)
            favorites.setWcIDMappedItems(favoriteItems.associateBy { it.circle.webCatalogID })

            val targetCustomMap = pendingMapId?.let { id -> event.maps.firstOrNull { it.id == id } }
                ?: selections.map.value?.let { current -> event.maps.firstOrNull { it.id == current.id } }
                ?: event.maps.firstOrNull()
            val targetMap = targetCustomMap?.let { cm -> maps.firstOrNull { it.id == cm.id } }
                ?: maps.firstOrNull()
            val targetDate = targetCustomMap?.let { cm -> dates.firstOrNull { it.id == cm.dayID } }
                ?: dates.firstOrNull()

            selections.setIsCorporate(false, persist = false)
            if (targetDate != null) selections.setDate(targetDate)
            if (targetMap != null) selections.setMap(targetMap)
            catalogCache.invalidate()
            unifier.show()
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            Log.e(TAG, "Failed to reload custom event", e)
        } finally {
            oasis.close()
            isReloadingData = false
        }
    }

    suspend fun reloadDemoData(eventNumber: Int) {
        if (isReloadingData) return
        isReloadingData = true

        try {
            demoState.selectedDataset = eventNumber
            events.displayCatalog()

            database.useStoreDirectory(CatalogDatabase.DEMO_STORE)
            database.reset()
            unifier.hide()
            unifier.clearSheetContent()

            withContext(Dispatchers.IO) {
                DemoData.install(context, database.dataStoreDir)
            }

            events.loadDemoData(eventNumber, DemoData.eventList())

            val activeEvent = WebCatalogEvent.Response.Event(id = eventNumber, number = eventNumber)
            database.prepare(activeEvent)
            withContext(Dispatchers.IO) { selections.reloadData(database) }

            withContext(Dispatchers.IO) {
                database.loadCommonImages()
                database.loadCircleImages()
            }

            favorites.setItems(emptyList())
            favorites.setWcIDMappedItems(emptyMap())

            finishReload(shouldResetSelections = true)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to load demo data", e)
            oasis.close()
            isReloadingData = false
        }
    }

    private suspend fun finishReload(shouldResetSelections: Boolean = false) {
        oasis.close()

        if (shouldResetSelections) {
            selections.resetSelections()
        }

        catalogCache.invalidate()

        val needDate = shouldResetSelections || selections.date.value == null
        val needMap = shouldResetSelections || selections.map.value == null
        if (needDate || needMap) {
            val (defaultDate, defaultMap) = withContext(Dispatchers.IO) {
                val date = if (needDate) selections.fetchDefaultDateSelection(database) else null
                val map = if (needMap) selections.fetchDefaultMapSelection(database) else null
                date to map
            }
            if (defaultDate != null) selections.setDate(defaultDate)
            if (defaultMap != null) selections.setMap(defaultMap)
        }

        if (!authenticator.isAuthenticating.value) {
            unifier.show()
        }
        isReloadingData = false
    }

    private suspend fun loadDataFromDatabase(
        activeEvent: com.tsubuzaki.circlesgo.api.catalog.WebCatalogEvent.Response.Event,
        authToken: OpenIDToken
    ) {
        val downloader = CatalogDatabaseDownloader(database)

        if (!database.isDownloaded(activeEvent)) {
            oasis.setHeaderText(context.getString(R.string.downloading))
            oasis.setBodyText(context.getString(R.string.downloading_text_database))
            downloader.downloadTextDatabase(activeEvent, authToken) { progress ->
                oasis.setProgress(progress)
            }

            oasis.setBodyText(context.getString(R.string.downloading_image_database))
            downloader.downloadImageDatabase(activeEvent, authToken) { progress ->
                oasis.setProgress(progress)
            }
        } else {
            database.prepare(activeEvent)
        }

        if (oasis.isShowing.value) {
            oasis.setBodyText(context.getString(R.string.loading_database))
        }

        coroutineScope {
            val selectionsJob = async(Dispatchers.IO) { selections.reloadData(database) }
            val favoritesJob = async { loadCachedFavorites() }
            selectionsJob.await()
            favoritesJob.await()
        }

        if (oasis.isShowing.value) {
            oasis.setHeaderText(context.getString(R.string.loading))
        }

        database.loadCommonImages()
        database.loadCircleImages()
    }

    private suspend fun loadCachedFavorites() {
        val (items, wcIDMappedItems) = withContext(Dispatchers.IO) { favoritesAPI.cached() }
        favorites.setItems(items)
        favorites.setWcIDMappedItems(wcIDMappedItems)
    }

    private suspend fun refreshFromNetwork(authToken: OpenIDToken, wasAlreadyDownloaded: Boolean) {
        if (authenticator.onlineState.value != OnlineState.ONLINE || authToken.accessToken.isEmpty()) return
        events.activeEvent.value?.let { activeEvent ->
            val downloader = CatalogDatabaseDownloader(database)
            if (!wasAlreadyDownloaded || database.corporate.hasData) {
                downloader.refreshCorporateDatabase(activeEvent, authToken)
            } else if (!hasDismissedCorporatePrompt(activeEvent.number)) {
                val info = downloader.fetchCorporateDatabaseInformation(activeEvent, authToken)
                if (info != null &&
                    events.activeEvent.value?.number == activeEvent.number &&
                    !database.corporate.hasData
                ) {
                    pendingCorporateDownload = PendingCorporateDownload(activeEvent, info)
                    _isCorporateDownloadPromptShowing.value = true
                }
            }
        }
        events.refresh(authToken)
        try {
            val (items, wcIDMappedItems) = favoritesAPI.all(authToken)
            favorites.setItems(items)
            favorites.setWcIDMappedItems(wcIDMappedItems)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to load favorites", e)
        }
    }

    suspend fun confirmCorporateDownload() {
        val pending = pendingCorporateDownload ?: return
        val authToken = authenticator.token.value ?: OpenIDToken()
        _isCorporateDownloadPromptShowing.value = false
        _isCorporateDownloadFailed.value = false
        oasis.open()
        oasis.setHeaderText(context.getString(R.string.downloading))
        oasis.setBodyText(context.getString(R.string.downloading_corporate_database))
        val didDownload = try {
            CatalogDatabaseDownloader(database).refreshCorporateDatabase(
                event = pending.event,
                authToken = authToken,
                informationOverride = pending.info,
                isActiveEvent = events.activeEvent.value?.number == pending.event.number
            ) { progress ->
                oasis.setProgress(progress)
            }
        } finally {
            oasis.close()
        }
        if (didDownload || database.corporate.hasData) {
            pendingCorporateDownload = null
        } else {
            _isCorporateDownloadFailed.value = true
        }
    }

    fun dismissCorporateDownloadPrompt() {
        pendingCorporateDownload?.let { markCorporatePromptDismissed(it.event.number) }
        pendingCorporateDownload = null
        _isCorporateDownloadPromptShowing.value = false
    }

    fun dismissCorporateDownloadFailure() {
        _isCorporateDownloadFailed.value = false
        pendingCorporateDownload = null
    }
}
