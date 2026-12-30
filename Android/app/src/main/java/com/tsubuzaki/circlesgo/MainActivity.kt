package com.tsubuzaki.circlesgo

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.view.ViewTreeObserver
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.lifecycleScope
import androidx.compose.runtime.CompositionLocalProvider
import com.tsubuzaki.circlesgo.api.catalog.FavoritesAPI
import com.tsubuzaki.circlesgo.auth.Authenticator
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapLink
import com.tsubuzaki.circlesgo.ui.customevents.SharedMapImportHost
import com.tsubuzaki.circlesgo.data.local.AttachmentsCache
import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.data.local.FavoritesCache
import com.tsubuzaki.circlesgo.data.local.VisitEntryCache
import com.tsubuzaki.circlesgo.data.local.CorporateCache
import com.tsubuzaki.circlesgo.state.CorporateState
import com.tsubuzaki.circlesgo.ui.shared.LocalCorporate
import com.tsubuzaki.circlesgo.ui.shared.LocalCustomEventStore
import com.tsubuzaki.circlesgo.data.local.WebCutImageCache
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.ui.shared.LocalAuthenticator
import com.tsubuzaki.circlesgo.ui.shared.LocalDemoMode
import com.tsubuzaki.circlesgo.ui.shared.LocalEvents
import com.tsubuzaki.circlesgo.ui.shared.LocalNavigator
import com.tsubuzaki.circlesgo.ui.shared.LocalSharedBuys
import com.tsubuzaki.circlesgo.ui.shared.LocalVisitsState
import com.tsubuzaki.circlesgo.ui.shared.LocalWebCutImageCache
import com.tsubuzaki.circlesgo.state.CatalogCache
import com.tsubuzaki.circlesgo.state.DataManager
import com.tsubuzaki.circlesgo.state.DemoState
import com.tsubuzaki.circlesgo.state.Events
import com.tsubuzaki.circlesgo.state.FavoritesState
import com.tsubuzaki.circlesgo.state.Mapper
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.state.Oasis
import com.tsubuzaki.circlesgo.state.UnifiedPath
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.state.VisitsState
import com.tsubuzaki.circlesgo.ui.login.LoginView
import com.tsubuzaki.circlesgo.ui.theme.CirclesGoTheme
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysHost
import com.tsubuzaki.circlesgo.state.GuidePictureInPicture
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysLiveUpdateService
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysSession
import com.tsubuzaki.circlesgo.ui.guest.GuestView
import com.tsubuzaki.circlesgo.ui.shared.CorporateDownloadDialog
import com.tsubuzaki.circlesgo.ui.shared.DataUpdateFailedDialog
import com.tsubuzaki.circlesgo.ui.sharedbuys.SharedBuysDebugScreen
import com.tsubuzaki.circlesgo.ui.navi.pip.GuidePipHost
import com.tsubuzaki.circlesgo.ui.unified.UnifiedView
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {

    private var authenticator: Authenticator? = null
    private var sharedBuys: SharedBuysSession? = null
    private var unifierState: Unifier? = null
    private var demoStateHolder: DemoState? = null
    private var guidePictureInPicture: GuidePictureInPicture? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val auth = Authenticator(this)
        authenticator = auth
        auth.setupReachability(lifecycleScope)

        val database = CatalogDatabase(this)
        val mapper = Mapper()
        val selections = UserSelections(this)
        val events = Events(this)
        val favorites = FavoritesState()
        val unifier = Unifier()
        unifierState = unifier
        val catalogCache = CatalogCache()
        val oasis = Oasis()
        val demoState = DemoState(this)
        demoStateHolder = demoState
        val customEvents = CustomEventStore(this)

        val favoritesCache = FavoritesCache(this)
        val favoritesAPI = FavoritesAPI(favoritesCache)
        val webCutImageCache = WebCutImageCache(this)
        val buysCache = BuysCache(this)
        val visitsState = VisitsState(VisitEntryCache(this)).also { it.loadAsync(lifecycleScope) }
        val attachmentsCache = AttachmentsCache(this)
        val corporate = CorporateState(database.corporate, CorporateCache(this)).also {
            it.loadCacheAsync(lifecycleScope)
        }

        val dataManager = DataManager(
            context = this,
            authenticator = auth,
            database = database,
            events = events,
            selections = selections,
            favorites = favorites,
            unifier = unifier,
            oasis = oasis,
            favoritesAPI = favoritesAPI,
            catalogCache = catalogCache,
            demoState = demoState
        )

        val hasDeepLink = intent.data?.scheme == "circles-app" || intent.data?.host == "circles.ktgk.app"
        sharedBuys = if (hasDeepLink) SharedBuysHost.session(this) else SharedBuysHost.sessionAsync(this)
        val navigator = Navigator(this, database, visitsState, corporate, lifecycleScope)
        val pictureInPicture = GuidePictureInPicture(this, navigator)
        pictureInPicture.register()
        guidePictureInPicture = pictureInPicture

        val isRedelivered = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (hasDeepLink && !isRedelivered) handleDeepLink(intent)

        enableEdgeToEdge()

        setContent {
            CirclesGoTheme {
                val isDemoActive by demoState.isActive.collectAsState()
                CompositionLocalProvider(
                    LocalAuthenticator provides auth,
                    LocalWebCutImageCache provides webCutImageCache,
                    LocalDemoMode provides isDemoActive,
                    LocalVisitsState provides visitsState,
                    LocalEvents provides events,
                    LocalSharedBuys provides sharedBuys,
                    LocalNavigator provides navigator,
                    LocalCorporate provides corporate,
                    LocalCustomEventStore provides customEvents
                ) {
                    val corporateLoadCount by database.corporate.loadCount.collectAsState()
                    LaunchedEffect(corporateLoadCount) {
                        if (corporateLoadCount > 0) {
                            corporate.reload()
                            if (!database.corporate.hasData) selections.setIsCorporate(false, persist = false)
                        }
                    }
                    val buys = sharedBuys
                    if (buys != null && buys.isDebugVisible) {
                        SharedBuysDebugScreen(buys) { buys.isDebugVisible = false }
                        return@CompositionLocalProvider
                    }
                    val darkenMapInDarkMode by selections.darkenMapInDarkMode.collectAsState()
                    GuidePipHost(pictureInPicture, navigator, darkenMapInDarkMode) {
                        Surface(
                            modifier = Modifier.fillMaxSize(),
                        ) {
                            val isAuthenticating by auth.isAuthenticating.collectAsState()
                            val isUsingWithoutAccount by auth.isUsingWithoutAccount.collectAsState()
                            val isReady by auth.isReady.collectAsState()
                            val token by auth.token.collectAsState()

                            // Checked before the login branch, since a guest has no account to sign in with.
                            if (buys != null && buys.isGuest) {
                                GuestView(session = buys)
                            } else if (isDemoActive) {
                                var hasTriggeredDemoLoad by rememberSaveable {
                                    mutableStateOf(false)
                                }
                                var previousDemoEventNumber by rememberSaveable {
                                    mutableStateOf<Int?>(null)
                                }

                                LaunchedEffect(Unit) {
                                    if (!hasTriggeredDemoLoad) {
                                        hasTriggeredDemoLoad = true
                                        val target = demoState.selectedDataset
                                        previousDemoEventNumber = target
                                        dataManager.reloadDemoData(target)
                                    }
                                }

                                val demoActiveEvent by events.activeEvent.collectAsState()
                                LaunchedEffect(demoActiveEvent) {
                                    val currentNumber = demoActiveEvent?.number
                                    if (currentNumber != null && hasTriggeredDemoLoad) {
                                        if (previousDemoEventNumber != null &&
                                            previousDemoEventNumber != currentNumber
                                        ) {
                                            previousDemoEventNumber = currentNumber
                                            dataManager.reloadDemoData(currentNumber)
                                        } else {
                                            previousDemoEventNumber = currentNumber
                                        }
                                    }
                                }

                                UnifiedView(
                                    unifier = unifier,
                                    mapper = mapper,
                                    database = database,
                                    selections = selections,
                                    events = events,
                                    favorites = favorites,
                                    catalogCache = catalogCache,
                                    oasis = oasis,
                                    favoritesAPI = favoritesAPI,
                                    authenticator = auth,
                                    buysCache = buysCache,
                                    visitsState = visitsState,
                                    attachmentsCache = attachmentsCache,
                                    onLogout = {
                                        hasTriggeredDemoLoad = false
                                        previousDemoEventNumber = null
                                        // Drop everything the demo session created:
                                        // its databases, event list, and selections
                                        demoState.reset()
                                        database.delete()
                                        database.useStoreDirectory(CatalogDatabase.DEFAULT_STORE)
                                        buysCache.clearAll()
                                        visitsState.clearAll()
                                        attachmentsCache.clearAll()
                                        corporate.clearAll()
                                        favorites.reset()
                                        selections.resetSelections()
                                        events.reset()
                                        catalogCache.invalidate()
                                        unifier.clearSheetContent()
                                        unifier.close()
                                    }
                                )
                            } else if (!isReady) {
                                return@Surface
                            } else if (isUsingWithoutAccount) {
                                val customRevision by customEvents.revision.collectAsState()
                                val activeCustomId by customEvents.activeEventId.collectAsState()
                                LaunchedEffect(activeCustomId, customRevision) {
                                    dataManager.reloadCustomEvent(customEvents)
                                }

                                UnifiedView(
                                    unifier = unifier,
                                    mapper = mapper,
                                    database = database,
                                    selections = selections,
                                    events = events,
                                    favorites = favorites,
                                    catalogCache = catalogCache,
                                    oasis = oasis,
                                    favoritesAPI = favoritesAPI,
                                    authenticator = auth,
                                    buysCache = buysCache,
                                    visitsState = visitsState,
                                    attachmentsCache = attachmentsCache,
                                    onLogout = {
                                        events.displayCatalog()
                                        database.reset()
                                        favorites.reset()
                                        selections.resetSelections()
                                        catalogCache.invalidate()
                                        unifier.clearSheetContent()
                                        unifier.close()
                                        auth.exitWithoutAccount()
                                    }
                                )
                            } else if (isAuthenticating || token == null) {
                                LoginView(
                                    authURL = { auth.authURL },
                                    onWithoutAccountTapped = {
                                        if (buys?.isGuest == true) buys.exitGuestMode()
                                        auth.enterWithoutAccount()
                                    }
                                )
                            } else {
                                var hasTriggeredInitialLoad by rememberSaveable {
                                    mutableStateOf(false)
                                }

                                LaunchedEffect(isReady, isAuthenticating, token) {
                                    if (isReady && !isAuthenticating && token != null && !hasTriggeredInitialLoad) {
                                        hasTriggeredInitialLoad = true
                                        dataManager.reloadData(shouldResetSelections = false)
                                    }
                                }

                                val activeEvent by events.activeEvent.collectAsState()
                                var previousActiveEventNumber by rememberSaveable {
                                    mutableStateOf<Int?>(
                                        null
                                    )
                                }

                                LaunchedEffect(activeEvent) {
                                    val currentNumber = activeEvent?.number
                                    if (currentNumber != null) {
                                        if (previousActiveEventNumber != null && previousActiveEventNumber != currentNumber) {
                                            dataManager.reloadData(shouldResetSelections = true)
                                        }
                                        previousActiveEventNumber = currentNumber
                                    }
                                }

                                UnifiedView(
                                    unifier = unifier,
                                    mapper = mapper,
                                    database = database,
                                    selections = selections,
                                    events = events,
                                    favorites = favorites,
                                    catalogCache = catalogCache,
                                    oasis = oasis,
                                    favoritesAPI = favoritesAPI,
                                    authenticator = auth,
                                    buysCache = buysCache,
                                    visitsState = visitsState,
                                    attachmentsCache = attachmentsCache,
                                    onLogout = {
                                        hasTriggeredInitialLoad = false
                                        database.delete()
                                        webCutImageCache.clear()
                                        favoritesCache.clear()
                                        buysCache.clearAll()
                                        visitsState.clearAll()
                                        attachmentsCache.clearAll()
                                        corporate.clearAll()
                                        buys?.forgetIdentity()
                                        favorites.reset()
                                        selections.wipeAll()
                                        events.reset()
                                        unifier.close()
                                        auth.resetAuthentication()
                                    }
                                )

                                val dataUpdateRequest by unifier.dataUpdateRequest.collectAsState()
                                LaunchedEffect(dataUpdateRequest) {
                                    if (dataUpdateRequest > 0) dataManager.updateData()
                                }

                                CorporateDownloadDialog(dataManager = dataManager)
                                DataUpdateFailedDialog(dataManager = dataManager)
                            }
                        }
                    }

                    SharedMapImportHost(
                        unifier = unifier,
                        customEvents = customEvents,
                        authenticator = auth,
                        onClosed = ::forgetMapLink,
                        onImported = {
                            if (buys?.isGuest == true) buys.stepOutOfGuestMode()
                            auth.enterWithoutAccount()
                        }
                    )
                }
            }
        }

        holdFirstFrameUntilReady(auth)
    }

    private fun holdFirstFrameUntilReady(auth: Authenticator) {
        val content = findViewById<View>(android.R.id.content)
        val deadline = SystemClock.uptimeMillis() + FIRST_FRAME_HOLD_LIMIT_MS
        content.viewTreeObserver.addOnPreDrawListener(object : ViewTreeObserver.OnPreDrawListener {
            override fun onPreDraw(): Boolean {
                val ready = auth.isReady.value && (sharedBuys?.isIdentityLoaded != false)
                if (!ready && SystemClock.uptimeMillis() < deadline) return false
                content.viewTreeObserver.removeOnPreDrawListener(this)
                return true
            }
        })
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleDeepLink(intent)
    }

    private fun handleDeepLink(intent: Intent) {
        intent.data?.let { uri ->
            SharedMapLink.request(uri)?.let { request ->
                if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) {
                    setIntent(intent)
                    unifierState?.requestSharedMapImport(request)
                }
                return
            }
            val session = sharedBuys
            if (uri.scheme == "circles-app" && BuildConfig.DEBUG && uri.host == "demo") {
                demoStateHolder?.activate()
                return
            }
            if (uri.scheme == "circles-app" && session != null) {
                when (uri.host.takeIf { BuildConfig.DEBUG || it == SharedBuysSession.JOIN_HOST }) {
                    "buys-selftest" -> {
                        session.runSelfTest()
                        session.isDebugVisible = true
                        return
                    }
                    "buys-debug" -> {
                        session.isDebugVisible = true
                        return
                    }
                    SharedBuysSession.JOIN_HOST -> {
                        requestBluetoothPermissions(session)
                        session.adoptIdentity()
                        session.join(uri, session.nickname)
                        unifierState?.setCurrentPath(UnifiedPath.BUYS)
                        unifierState?.show()
                        return
                    }
                    "buys-add" -> {
                        session.addItem(
                            uri.getQueryParameter("name").orEmpty(),
                            uri.getQueryParameter("cost")?.toIntOrNull() ?: 0,
                            1
                        )
                        return
                    }
                    "buys-cycle" -> {
                        val itemId = uri.getQueryParameter("item")
                        session.items.firstOrNull { it.id == itemId }?.let { session.cycle(it) }
                        return
                    }
                }
            }
            if (uri.scheme == "circles-app") {
                val gotCode = authenticator?.getAuthenticationCode(uri) ?: false
                if (gotCode) {
                    lifecycleScope.launch {
                        val auth = authenticator ?: return@launch
                        auth.isReady.first { it }
                        auth.getAuthenticationToken()
                    }
                }
            }
        }
    }

    /** Keeps a finished map link from opening again when the activity is recreated. */
    private fun forgetMapLink() {
        if (intent.data?.let(SharedMapLink::request) != null) intent = Intent(intent).setData(null)
    }

    private fun requestBluetoothPermissions(session: SharedBuysSession) {
        val missing = session.missingBluetoothPermissions()
        if (missing.isNotEmpty()) {
            androidx.core.app.ActivityCompat.requestPermissions(
                this,
                missing.toTypedArray(),
                BLUETOOTH_PERMISSION_REQUEST
            )
        }
    }

    override fun onResume() {
        super.onResume()
        sharedBuys?.resume()
        if (sharedBuys?.isActive == true) SharedBuysLiveUpdateService.start(this)
        requestNotificationPermission()
    }

    /** Only asked during a session, which is the only time the Live Update shows. */
    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (sharedBuys?.isActive != true) return
        val permission = android.Manifest.permission.POST_NOTIFICATIONS
        if (checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) return
        requestPermissions(arrayOf(permission), NOTIFICATION_PERMISSION_REQUEST)
    }

    override fun onPause() {
        super.onPause()
        // An active session keeps its socket, which the relay's push needs.
        val buys = sharedBuys
        if (isFinishing && buys?.isActive != true) buys?.pause()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray,
        deviceId: Int
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults, deviceId)
        // startBluetooth() bails without the permissions, so retry after the grant.
        if (requestCode == BLUETOOTH_PERMISSION_REQUEST) sharedBuys?.startBluetooth()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        guidePictureInPicture?.enterIfNeeded()
    }

    override fun onDestroy() {
        super.onDestroy()
        guidePictureInPicture?.unregister()
        authenticator?.teardownReachability()
        // The session outlives the activity, so only an idle one is released.
        val buys = sharedBuys
        if (buys?.isActive != true) buys?.close()
    }

    companion object {
        private const val BLUETOOTH_PERMISSION_REQUEST = 4001
        private const val NOTIFICATION_PERMISSION_REQUEST = 4002
        private const val FIRST_FRAME_HOLD_LIMIT_MS = 1000L
    }
}
