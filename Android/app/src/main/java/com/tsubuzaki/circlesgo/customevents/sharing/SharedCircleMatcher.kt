package com.tsubuzaki.circlesgo.customevents.sharing

import com.tsubuzaki.circlesgo.customevents.CustomCircle

/** Pairs circles in a newer copy of a map with the ones already on this device. */
class SharedCircleMatcher(existing: List<CustomCircle>, incoming: List<CustomCircle>) {

    private data class Person(val circleName: String, val penName: String, val dayID: Int)

    private data class Booth(val mapID: Int, val blockName: String, val spaceNumber: Int, val suffix: Int)

    /** Indexes of existing circles by index of incoming circle. */
    val matches: Map<Int, Int> get() = pairs

    private val pairs = mutableMapOf<Int, Int>()
    private val usedIndexes = mutableSetOf<Int>()

    init {
        val bySourceID = mutableMapOf<Int, Int>()
        existing.forEachIndexed { index, circle -> circle.sourceID?.let { bySourceID.putIfAbsent(it, index) } }
        incoming.forEachIndexed { index, circle ->
            val match = bySourceID[circle.id] ?: return@forEachIndexed
            if (person(existing[match]) == person(circle) || booth(existing[match]) == booth(circle)) {
                pair(index, match)
            }
        }
        pairUnique(existing, incoming) { person(it) to booth(it) }
        pairUnique(existing, incoming) { person(it) }
    }

    private fun person(circle: CustomCircle) = Person(circle.circleName, circle.penName, circle.dayID)

    private fun booth(circle: CustomCircle) =
        Booth(circle.mapID, circle.blockName, circle.spaceNumber, circle.spaceNumberSuffix)

    private fun pair(index: Int, match: Int) {
        if (index !in pairs && usedIndexes.add(match)) pairs[index] = match
    }

    /** Only pairs circles whose key appears once on each side, so notes never land on a lookalike. */
    private fun <Key> pairUnique(
        existing: List<CustomCircle>,
        incoming: List<CustomCircle>,
        key: (CustomCircle) -> Key
    ) {
        val candidates = existing.indices.groupBy { key(existing[it]) }
        for ((value, indexes) in incoming.indices.groupBy { key(incoming[it]) }) {
            val match = candidates[value]?.singleOrNull() ?: continue
            pair(indexes.singleOrNull() ?: continue, match)
        }
    }
}
