package com.tsubuzaki.circlesgo.customevents.sharing

import com.tsubuzaki.circlesgo.customevents.CustomCircle
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.CustomMap
import com.tsubuzaki.circlesgo.customevents.CustomMapSpace
import com.tsubuzaki.circlesgo.customevents.MapRect

/** Moves an event onto a newer copy of its maps without losing the circles the user added. */
class SharedMapMerger(shared: SharedMapPackage, private val original: CustomEvent) {

    /** The ID each incoming circle has in the merged event. */
    val incomingCircleIDs: Map<Int, Int>

    val event: CustomEvent

    private val maps = shared.maps
    private var nextBlockID: Int
    private var nextCircleID: Int

    init {
        val base = original.copy(
            name = shared.name.ifEmpty { original.name },
            days = shared.days,
            maps = maps,
            revision = shared.revision,
            importedRevision = shared.revision
        ).advancingNextIDs()
        nextBlockID = base.nextBlockID
        nextCircleID = base.nextCircleID

        val isOwnEvent = original.importedRevision == null
        val circles = original.circles.map { circle ->
            relocated(circle).copy(sourceID = circle.sourceID ?: if (isOwnEvent) circle.id else null)
        }.toMutableList()
        val matches = SharedCircleMatcher(circles, shared.circles).matches
        val mergedIDs = mutableMapOf<Int, Int>()
        shared.circles.forEachIndexed { index, incoming ->
            val match = matches[index]
            val merged = if (match != null) {
                val existing = circles[match]
                incoming.copy(
                    id = existing.id,
                    memo = existing.memo,
                    colorRawValue = existing.colorRawValue,
                    cutImageFilename = existing.cutImageFilename,
                    sourceID = incoming.id
                ).also { circles[match] = it }
            } else {
                incoming.copy(id = nextCircleID++, sourceID = incoming.id).also { circles.add(it) }
            }
            mergedIDs[incoming.id] = merged.id
        }
        incomingCircleIDs = mergedIDs
        event = base.copy(
            circles = circles,
            nextBlockID = nextBlockID,
            nextCircleID = nextCircleID
        ).advancingNextIDs()
    }

    private fun relocated(circle: CustomCircle): CustomCircle {
        val destination = destination(circle)
        if (destination != null) {
            val (map, space) = destination
            return circle.copy(
                mapID = map.id,
                dayID = map.dayID,
                blockID = space.blockID,
                blockName = space.blockName,
                spaceNumber = space.spaceNumber,
                spaceNumberSuffix = if (space.spaceNumber == 0) -1 else circle.spaceNumberSuffix
            )
        }
        val map = maps.firstOrNull { it.id == circle.mapID } ?: maps.first()
        return circle.copy(mapID = map.id, dayID = map.dayID, blockID = nextBlockID++)
    }

    private fun destination(circle: CustomCircle): Pair<CustomMap, CustomMapSpace>? {
        fun isSameLabel(space: CustomMapSpace) =
            space.blockName == circle.blockName && space.spaceNumber == circle.spaceNumber

        val isLabelled = circle.blockName != "?"
        maps.firstOrNull { it.id == circle.mapID }?.let { map ->
            val space = map.spaces.firstOrNull { it.blockID == circle.blockID && isSameLabel(it) }
                ?: map.spaces.takeIf { isLabelled }?.firstOrNull(::isSameLabel)
                ?: spaceAtSamePosition(circle, map)
            if (space != null) return map to space
        }
        if (!isLabelled) return null
        return maps.firstNotNullOfOrNull { map -> map.spaces.firstOrNull(::isSameLabel)?.let { map to it } }
    }

    private fun spaceAtSamePosition(circle: CustomCircle, map: CustomMap): CustomMapSpace? {
        val oldMap = original.maps.firstOrNull { it.id == circle.mapID } ?: return null
        val oldSpace = oldMap.spaces.firstOrNull {
            it.blockID == circle.blockID && it.spaceNumber == circle.spaceNumber
        } ?: return null
        val rect = oldSpace.rect(oldMap.spaceSize)
        val x = rect.centerX * map.imageWidth / oldMap.imageWidth
        val y = rect.centerY * map.imageHeight / oldMap.imageHeight
        return map.spaces
            .filter { it.rect(map.spaceSize).contains(x, y) }
            .minByOrNull { space -> space.rect(map.spaceSize).let { it.width * it.height } }
    }

    private fun CustomMapSpace.rect(defaultSize: Int) = MapRect(
        x.toFloat(),
        y.toFloat(),
        (width ?: defaultSize).toFloat(),
        (height ?: defaultSize).toFloat()
    )
}
