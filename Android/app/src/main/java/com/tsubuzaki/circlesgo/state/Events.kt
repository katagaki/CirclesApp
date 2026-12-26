package com.tsubuzaki.circlesgo.state

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit
import com.tsubuzaki.circlesgo.api.OnlineState
import com.tsubuzaki.circlesgo.api.auth.OpenIDToken
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogAPI
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogEvent
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.withContext
import org.json.JSONObject

class Events(private val context: Context) {

    companion object {
        private const val PREFS_NAME = "circles_prefs"
        private const val ACTIVE_EVENT_NUMBER_KEY = "Events.Active.Number"
        private const val ACTIVE_EVENT_IS_LATEST_KEY = "Events.Active.IsLatest"
        private const val PARTICIPATION_KEY = "My.Participation"
        private const val NO_CUSTOM_EVENT = 0
    }

    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    var eventData: WebCatalogEvent.Response? = null
        private set
    var latestEvent: WebCatalogEvent.Response.Event? = null
        private set

    private var isEventDataFresh = false

    private val _activeEvent = MutableStateFlow<WebCatalogEvent.Response.Event?>(null)
    val activeEvent: StateFlow<WebCatalogEvent.Response.Event?> = _activeEvent

    var activeEventNumber: Int = prefs.getInt(ACTIVE_EVENT_NUMBER_KEY, -1)
        private set

    private var customEventNumber by mutableStateOf<Int?>(null)

    /** The event on screen. Notes, buys and visits belong to this one, not to the catalog left selected. */
    val displayedEventNumber: Int
        get() = customEventNumber ?: activeEventNumber

    fun displayCustomEvent(number: Int?) {
        customEventNumber = number ?: NO_CUSTOM_EVENT
    }

    fun displayCatalog() {
        customEventNumber = null
    }

    private val _isActiveEventLatestFlow = MutableStateFlow(
        prefs.getBoolean(ACTIVE_EVENT_IS_LATEST_KEY, false)
    )

    val isActiveEventLatestFlow: StateFlow<Boolean> = _isActiveEventLatestFlow

    var isActiveEventLatest: Boolean
        get() = prefs.getBoolean(ACTIVE_EVENT_IS_LATEST_KEY, false)
        set(value) {
            prefs.edit { putBoolean(ACTIVE_EVENT_IS_LATEST_KEY, value) }
            _isActiveEventLatestFlow.value = value
        }

    fun reset() {
        eventData = null
        isEventDataFresh = false
        latestEvent = null
        activeEventNumber = -1
        _activeEvent.value = null
        _isActiveEventLatestFlow.value = false
        prefs.edit {
            remove(ACTIVE_EVENT_NUMBER_KEY)
            remove(ACTIVE_EVENT_IS_LATEST_KEY)
        }
    }

    fun setActiveEvent(number: Int) {
        if (activeEventNumber != number) {
            activeEventNumber = number
            prefs.edit { putInt(ACTIVE_EVENT_NUMBER_KEY, activeEventNumber) }

            val eventInList = eventData?.list?.firstOrNull { it.number == activeEventNumber }
            if (eventInList != null) {
                _activeEvent.value = WebCatalogEvent.Response.Event(
                    id = eventInList.id,
                    number = activeEventNumber
                )
            }
        }
    }

    suspend fun prepare(authToken: OpenIDToken) {
        if (eventData == null || latestEvent == null) {
            val cached = withContext(Dispatchers.IO) { WebCatalogAPI.cachedEvents(context) }
            if (cached != null) {
                useEventData(cached)
            } else {
                useEventData(WebCatalogAPI.events(authToken, context) ?: return)
                isEventDataFresh = true
            }
        }
        applyEventData()
    }

    suspend fun refresh(authToken: OpenIDToken) {
        if (isEventDataFresh) return
        val fetched = WebCatalogAPI.events(authToken, context) ?: return
        isEventDataFresh = true
        useEventData(fetched)
        applyEventData()
    }

    private fun useEventData(response: WebCatalogEvent.Response) {
        eventData = response
        latestEvent = response.list.firstOrNull { it.id == response.latestEventID }
    }

    private fun applyEventData() {
        val data = eventData ?: return
        val latest = latestEvent ?: return
        if (data.list.none { it.number == activeEventNumber }) {
            activeEventNumber = latest.number
            prefs.edit { putInt(ACTIVE_EVENT_NUMBER_KEY, activeEventNumber) }
        }
        isActiveEventLatest = activeEventNumber == data.latestEventNumber

        val eventInList = data.list.firstOrNull { it.number == activeEventNumber }
        if (eventInList != null) {
            _activeEvent.value = WebCatalogEvent.Response.Event(
                id = eventInList.id,
                number = activeEventNumber
            )
        }
    }

    fun loadDemoData(activeEventNumber: Int, response: WebCatalogEvent.Response) {
        eventData = response
        latestEvent = response.list.firstOrNull { it.number == response.latestEventNumber }
        this.activeEventNumber = activeEventNumber
        prefs.edit { putInt(ACTIVE_EVENT_NUMBER_KEY, activeEventNumber) }
        isActiveEventLatest = activeEventNumber == response.latestEventNumber

        val eventInList = response.list.firstOrNull { it.number == activeEventNumber }
        _activeEvent.value = WebCatalogEvent.Response.Event(
            id = eventInList?.id ?: activeEventNumber,
            number = activeEventNumber
        )
    }

    suspend fun refreshEventList(authToken: OpenIDToken) {
        val fetched = WebCatalogAPI.events(authToken, context) ?: return
        eventData = fetched
        latestEvent = fetched.list.firstOrNull { it.id == fetched.latestEventID }
    }

    fun updateActiveEvent(onlineState: OnlineState) {
        when (onlineState) {
            OnlineState.ONLINE -> {
                val eventInList = eventData?.list?.firstOrNull { it.number == activeEventNumber }
                if (eventInList != null) {
                    _activeEvent.value = WebCatalogEvent.Response.Event(
                        id = eventInList.id,
                        number = activeEventNumber
                    )
                }
            }

            OnlineState.OFFLINE -> {
                _activeEvent.value = WebCatalogEvent.Response.Event(
                    id = activeEventNumber,
                    number = activeEventNumber
                )
            }

            OnlineState.UNDETERMINED -> {}
        }
    }

    fun participationInfo(day: Int): String? {
        val participationJson = prefs.getString(PARTICIPATION_KEY, null) ?: return null
        return try {
            val json = JSONObject(participationJson)
            val eventObj = json.optJSONObject(activeEventNumber.toString()) ?: return null
            eventObj.optString(day.toString(), null)
        } catch (e: Exception) {
            null
        }
    }

    fun setParticipation(day: Int, value: String) {
        val participationJson = prefs.getString(PARTICIPATION_KEY, null)
        val json = if (participationJson != null) {
            try {
                JSONObject(participationJson)
            } catch (e: Exception) {
                JSONObject()
            }
        } else {
            JSONObject()
        }

        val eventKey = activeEventNumber.toString()
        val eventObj = json.optJSONObject(eventKey) ?: JSONObject()
        eventObj.put(day.toString(), value)
        json.put(eventKey, eventObj)

        prefs.edit { putString(PARTICIPATION_KEY, json.toString()) }
    }
}
