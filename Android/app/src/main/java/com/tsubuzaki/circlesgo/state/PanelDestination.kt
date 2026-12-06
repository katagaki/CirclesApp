package com.tsubuzaki.circlesgo.state

import com.tsubuzaki.circlesgo.database.tables.ComiketCircle
import com.tsubuzaki.circlesgo.database.tables.CorporateBooth

sealed interface PanelDestination {
    data object Tabs : PanelDestination
    data class CircleDetail(
        val circle: ComiketCircle,
        val navigationIDs: List<Int>? = null
    ) : PanelDestination
    data class CorporateDetail(
        val booth: CorporateBooth
    ) : PanelDestination
    data object RoutePriority : PanelDestination
}
