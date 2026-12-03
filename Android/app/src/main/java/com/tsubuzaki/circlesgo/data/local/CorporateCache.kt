package com.tsubuzaki.circlesgo.data.local

import android.content.Context
import androidx.core.content.edit
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

class CorporateCache(context: Context) {

    companion object {
        private const val PREFS_NAME = "circles_corporate_cache"
        private const val FAVORITES_KEY = "favorites"
        private const val VISITS_KEY = "visits"
        private const val HAS_SEEN_SYNC_NOTICE_KEY = "has_seen_sync_notice"
        private val json by lazy { Json { ignoreUnknownKeys = true } }
    }

    @Serializable
    data class Favorite(
        val eventNumber: Int,
        val boothID: Int,
        val color: Int,
        val memo: String = "",
        val updateDate: Long = 0
    )

    @Serializable
    data class Visit(
        val eventNumber: Int,
        val boothID: Int,
        val visitDate: Long
    )

    private val appContext = context.applicationContext
    private val prefs by lazy { appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE) }

    var hasSeenSyncNotice: Boolean
        get() = prefs.getBoolean(HAS_SEEN_SYNC_NOTICE_KEY, false)
        set(value) = prefs.edit { putBoolean(HAS_SEEN_SYNC_NOTICE_KEY, value) }

    fun favorites(): List<Favorite> = load(FAVORITES_KEY)

    fun saveFavorites(favorites: List<Favorite>) = save(FAVORITES_KEY, favorites)

    fun visits(): List<Visit> = load(VISITS_KEY)

    fun saveVisits(visits: List<Visit>) = save(VISITS_KEY, visits)

    fun clear() {
        prefs.edit { clear() }
    }

    private inline fun <reified T> load(key: String): List<T> {
        val encoded = prefs.getString(key, null) ?: return emptyList()
        return try {
            json.decodeFromString(encoded)
        } catch (e: Exception) {
            emptyList()
        }
    }

    private inline fun <reified T> save(key: String, values: List<T>) {
        prefs.edit { putString(key, json.encodeToString(values)) }
    }
}
