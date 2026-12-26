package com.tsubuzaki.circlesgo.customevents.sharing

import com.tsubuzaki.circlesgo.customevents.CustomEvent
import kotlinx.serialization.Serializable
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

@Serializable
data class SharedMapManifest(
    val version: Int = CURRENT_VERSION,
    val id: String,
    val revision: Int = 1,
    val name: String,
    val days: List<Day> = emptyList(),
    val maps: List<Map> = emptyList(),
    val circles: List<Circle> = emptyList(),
    val eventDate: String? = null,
    val source: String? = null
) {
    @Serializable
    data class Day(
        val id: Int,
        val label: String,
        val date: String
    )

    @Serializable
    data class Map(
        val id: Int,
        val dayID: Int,
        val name: String,
        val image: String = "",
        val width: Int,
        val height: Int,
        val spaceSize: Int,
        val supportsSubspaces: Boolean = true,
        val spaces: List<Space> = emptyList(),
        val fingerprint: String? = null
    )

    @Serializable
    data class Space(
        val blockID: Int,
        val block: String,
        val number: Int,
        val name: String? = null,
        val x: Int,
        val y: Int,
        val width: Int? = null,
        val height: Int? = null,
        val layout: Int = 1
    )

    @Serializable
    data class Circle(
        val id: Int,
        val dayID: Int,
        val mapID: Int,
        val blockID: Int,
        val block: String,
        val number: Int,
        val suffix: Int = -1,
        val name: String,
        val penName: String = "",
        val description: String = "",
        val url: String = "",
        val twitterURL: String = "",
        val pixivURL: String = "",
        val cut: String? = null
    )

    companion object {
        const val CURRENT_VERSION = 1

        fun formatIsoDate(epochMillis: Long): String =
            Instant.ofEpochMilli(epochMillis).atZone(ZoneId.systemDefault()).toLocalDate().toString()

        fun parseIsoDate(date: String): Long? =
            runCatching { LocalDate.parse(date) }.getOrNull()
                ?.atStartOfDay(ZoneId.systemDefault())?.toInstant()?.toEpochMilli()

        fun fromEvent(event: CustomEvent, includesCircles: Boolean): SharedMapManifest {
            return SharedMapManifest(
                version = CURRENT_VERSION,
                id = event.shareID ?: event.id,
                revision = event.revision ?: 1,
                name = event.name,
                days = event.days.map {
                    Day(id = it.id, label = it.label, date = formatIsoDate(it.epochMillis))
                },
                maps = event.maps.map { map ->
                    Map(
                        id = map.id,
                        dayID = map.dayID,
                        name = map.hallName,
                        image = "maps/${map.id}.webp",
                        width = map.imageWidth,
                        height = map.imageHeight,
                        spaceSize = map.spaceSize,
                        supportsSubspaces = map.supportsSubspaces,
                        spaces = map.spaces.map { space ->
                            Space(
                                blockID = space.blockID,
                                block = space.blockName,
                                number = space.spaceNumber,
                                name = space.name,
                                x = space.x,
                                y = space.y,
                                width = space.width,
                                height = space.height,
                                layout = space.layoutTypeRaw
                            )
                        }
                    )
                },
                circles = if (includesCircles) {
                    event.circles.map { circle ->
                        Circle(
                            id = circle.id,
                            dayID = circle.dayID,
                            mapID = circle.mapID,
                            blockID = circle.blockID,
                            block = circle.blockName,
                            number = circle.spaceNumber,
                            suffix = circle.spaceNumberSuffix,
                            name = circle.circleName,
                            penName = circle.penName,
                            description = circle.descriptionText,
                            url = circle.urlString,
                            twitterURL = circle.twitterURLString,
                            pixivURL = circle.pixivURLString,
                            cut = circle.cutImageFilename?.let { "cuts/${circle.id}.jpg" }
                        )
                    }
                } else {
                    emptyList()
                }
            )
        }
    }
}
