package com.tsubuzaki.circlesgo.ui.route

import android.graphics.Bitmap
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.database.DataFetcher
import com.tsubuzaki.circlesgo.database.tables.CorporateLayout
import com.tsubuzaki.circlesgo.state.ComiketHall
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.wayfinding.RouteDestination
import com.tsubuzaki.circlesgo.wayfinding.corporateFloors
import com.tsubuzaki.circlesgo.wayfinding.routeRect
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal class RouteOriginMap(
    val image: Bitmap,
    val key: String,
    val name: String? = null,
    val layouts: List<CorporateLayout> = emptyList(),
    val destinationFloor: OpenEndRange<Double>? = null
) {
    companion object {
        suspend fun load(destination: RouteDestination, database: CatalogDatabase): RouteOriginMap? =
            withContext(Dispatchers.IO) {
                when (destination) {
                    is RouteDestination.Circle -> {
                        val circle = destination.circle
                        val mapID = DataFetcher(database.getTextDatabase()).mapID(circle.blockID)
                        val map = database.maps().firstOrNull { it.id == mapID } ?: return@withContext null
                        val hall = ComiketHall.fromValue(map.filename) ?: return@withContext null
                        val image = database.mapImage(hall.value, circle.day, usingHighDefinition = true)
                            ?: return@withContext null
                        RouteOriginMap(image, Navigator.mapKey(map.id, circle.day), map.name)
                    }
                    is RouteDestination.Booth -> {
                        val area = database.corporate.maps().firstOrNull()?.area ?: return@withContext null
                        val layouts = database.corporate.layouts(area)
                        val target = layouts.firstOrNull { it.boothID == destination.booth.id } ?: return@withContext null
                        val floor = corporateFloors(layouts.map { it.routeRect }).firstOrNull { target.routeRect.midY in it }
                        val image = database.corporate.mapImage(area) ?: return@withContext null
                        RouteOriginMap(
                            image, Navigator.corporateMapKey(destination.booth.eventNumber),
                            layouts = layouts, destinationFloor = floor
                        )
                    }
                }
            }
    }
}
