package com.tsubuzaki.circlesgo.state

import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.data.local.CorporateCache
import com.tsubuzaki.circlesgo.database.CorporateDatabase
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth
import com.tsubuzaki.circlesgo.database.tables.CorporateLayout
import com.tsubuzaki.circlesgo.database.tables.CorporateMap
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class CorporateState(
    private val database: CorporateDatabase,
    private val cache: CorporateCache
) {

    data class Floor(
        val map: CorporateMap,
        val layouts: List<CorporateLayout>
    )

    private val _booths = MutableStateFlow<List<CorporateBooth>>(emptyList())
    val booths: StateFlow<List<CorporateBooth>> = _booths

    private val _floor = MutableStateFlow<Floor?>(null)
    val floor: StateFlow<Floor?> = _floor

    private val _favorites = MutableStateFlow<List<CorporateCache.Favorite>>(emptyList())
    val favorites: StateFlow<List<CorporateCache.Favorite>> = _favorites

    private val _visits = MutableStateFlow<List<CorporateCache.Visit>>(emptyList())
    val visits: StateFlow<List<CorporateCache.Visit>> = _visits

    fun loadCacheAsync(scope: CoroutineScope) {
        scope.launch(Dispatchers.IO) {
            _favorites.value = cache.favorites()
            _visits.value = cache.visits()
        }
    }

    val hasSeenSyncNotice: Boolean get() = cache.hasSeenSyncNotice

    fun markSyncNoticeSeen() {
        cache.hasSeenSyncNotice = true
    }

    suspend fun reload() {
        val (booths, floor) = withContext(Dispatchers.IO) {
            val booths = database.booths()
            val floor = database.maps().firstOrNull()?.let { Floor(it, database.layouts(it.area)) }
            booths to floor
        }
        _booths.value = booths
        _floor.value = floor
    }

    fun favorite(boothID: Int, eventNumber: Int): CorporateCache.Favorite? =
        _favorites.value.firstOrNull { it.boothID == boothID && it.eventNumber == eventNumber }

    fun favoriteColors(eventNumber: Int): Map<Int, WebCatalogColor> =
        _favorites.value.filter { it.eventNumber == eventNumber }.associate { favorite ->
            favorite.boothID to (WebCatalogColor.entries.find { it.value == favorite.color }
                ?: WebCatalogColor.UNCOLORED)
        }

    fun setFavorite(boothID: Int, eventNumber: Int, color: WebCatalogColor, memo: String) {
        val updated = _favorites.value.filterNot { it.boothID == boothID && it.eventNumber == eventNumber } +
            CorporateCache.Favorite(eventNumber, boothID, color.value, memo, System.currentTimeMillis())
        _favorites.value = updated
        cache.saveFavorites(updated)
    }

    fun removeFavorite(boothID: Int, eventNumber: Int) {
        val updated = _favorites.value.filterNot { it.boothID == boothID && it.eventNumber == eventNumber }
        _favorites.value = updated
        cache.saveFavorites(updated)
    }

    fun isVisited(boothID: Int, eventNumber: Int): Boolean =
        _visits.value.any { it.boothID == boothID && it.eventNumber == eventNumber }

    fun visitedBoothIDs(eventNumber: Int): Set<Int> =
        _visits.value.filter { it.eventNumber == eventNumber }.map { it.boothID }.toSet()

    fun setVisited(boothID: Int, eventNumber: Int, isVisited: Boolean) {
        val others = _visits.value.filterNot { it.boothID == boothID && it.eventNumber == eventNumber }
        val updated = if (isVisited) {
            others + CorporateCache.Visit(eventNumber, boothID, System.currentTimeMillis())
        } else {
            others
        }
        _visits.value = updated
        cache.saveVisits(updated)
    }

    fun clearAll() {
        cache.clear()
        _favorites.value = emptyList()
        _visits.value = emptyList()
    }
}
