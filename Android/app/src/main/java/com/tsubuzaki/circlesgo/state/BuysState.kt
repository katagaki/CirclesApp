package com.tsubuzaki.circlesgo.state

import com.tsubuzaki.circlesgo.data.local.BuysCache
import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

class BuysState {
    private val _entries = MutableStateFlow<List<BuysCache.BuyEntry>>(emptyList())
    val entries: StateFlow<List<BuysCache.BuyEntry>> = _entries

    private val _circlesByID = MutableStateFlow<Map<Int, ComiketCircle>>(emptyMap())
    val circlesByID: StateFlow<Map<Int, ComiketCircle>> = _circlesByID

    fun update(entries: List<BuysCache.BuyEntry>, circlesByID: Map<Int, ComiketCircle>) {
        _entries.value = entries
        _circlesByID.value = circlesByID
    }
}
