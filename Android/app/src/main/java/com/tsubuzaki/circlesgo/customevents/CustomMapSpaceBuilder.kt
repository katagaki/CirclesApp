package com.tsubuzaki.circlesgo.customevents

import kotlin.math.max
import kotlin.math.roundToInt

class CustomMapSpaceBuilder(
    startingBlockID: Int,
    existing: List<CustomMapSpace> = emptyList()
) {
    private val _spaces = mutableListOf<CustomMapSpace>()
    val spaces: List<CustomMapSpace> get() = _spaces

    var nextBlockID: Int = startingBlockID
        private set

    private val blockIDs = mutableMapOf<String, Int>()
    private val usedIDs = mutableSetOf<String>()

    init {
        for (space in existing) {
            if (blockIDs[space.blockName] == null) {
                blockIDs[space.blockName] = space.blockID
            }
        }
    }

    fun add(
        rect: MapRect,
        fixedBlockID: Int? = null,
        blockName: String,
        spaceNumber: Int,
        name: String? = null,
        layoutTypeRaw: Int = 1
    ): CustomMapSpace {
        var blockId = fixedBlockID ?: blockIdFor(blockName)
        var number = spaceNumber
        while (usedIDs.contains("$blockId-$number")) {
            if (number == 0) {
                blockId = nextBlockID++
            } else {
                number += 1
            }
        }
        val trimmedName = name?.trim().orEmpty()
        val space = CustomMapSpace(
            blockID = blockId,
            blockName = blockName,
            spaceNumber = number,
            name = trimmedName.ifEmpty { null },
            x = rect.x.roundToInt(),
            y = rect.y.roundToInt(),
            width = max(6, rect.width.roundToInt()),
            height = max(6, rect.height.roundToInt()),
            layoutTypeRaw = if (layoutTypeRaw > 0) layoutTypeRaw else 1
        )
        usedIDs.add(space.id)
        _spaces.add(space)
        return space
    }

    private fun blockIdFor(name: String): Int {
        return blockIDs.getOrPut(name) { nextBlockID++ }
    }
}
