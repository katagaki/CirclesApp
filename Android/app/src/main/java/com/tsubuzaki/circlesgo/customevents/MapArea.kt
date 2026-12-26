package com.tsubuzaki.circlesgo.customevents

import java.text.Normalizer
import java.util.UUID

data class MapRect(
    val x: Float,
    val y: Float,
    val width: Float,
    val height: Float
) {
    val right: Float get() = x + width
    val bottom: Float get() = y + height
    val centerX: Float get() = x + width * 0.5f
    val centerY: Float get() = y + height * 0.5f

    fun contains(px: Float, py: Float): Boolean =
        px >= x && px <= right && py >= y && py <= bottom

    fun scaled(factor: Float): MapRect =
        MapRect(x * factor, y * factor, width * factor, height * factor)
}

data class MapAreaOrigin(
    val blockID: Int? = null,
    val blockName: String,
    val spaceNumber: Int,
    val code: String,
    val name: String
)

data class MapArea(
    val id: String = UUID.randomUUID().toString(),
    val rect: MapRect,
    val code: String = "",
    val name: String = "",
    val layoutTypeRaw: Int = 1,
    val origin: MapAreaOrigin? = null,
    val isUncertain: Boolean = false,
    val isChecked: Boolean = false
) {
    val needsCheck: Boolean
        get() = !isChecked && (isUncertain || (code.isBlank() && name.isBlank()))

    val keepsOrigin: Boolean
        get() {
            val o = origin ?: return false
            return code == o.code && (code.isNotEmpty() || name == o.name)
        }

    fun identifier(): Pair<String, Int>? {
        val o = origin
        if (o != null && keepsOrigin) return o.blockName to o.spaceNumber
        val normalizedCode = Normalizer.normalize(code, Normalizer.Form.NFKC).trim()
        val trimmedName = name.trim()
        if (normalizedCode.isEmpty()) {
            return if (trimmedName.isEmpty()) null else trimmedName to 0
        }
        var digitCount = 0
        for (i in normalizedCode.length - 1 downTo 0) {
            val ch = normalizedCode[i]
            if (ch in '0'..'9') digitCount++ else break
        }
        if (digitCount > 0) {
            val number = normalizedCode.substring(normalizedCode.length - digitCount).toIntOrNull()
            if (number != null && number > 0) {
                return normalizedCode.substring(0, normalizedCode.length - digitCount) to number
            }
        }
        return normalizedCode to 0
    }

    companion object {
        fun fromSpace(space: CustomMapSpace, defaultSize: Int): MapArea {
            val spaceName = space.name.orEmpty()
            val isUnknown = space.blockName == "?" || (space.spaceNumber == 0 && space.blockName == spaceName)
            val areaCode = if (isUnknown) "" else formatSpaceCode(space.blockName, space.spaceNumber)
            return MapArea(
                rect = MapRect(
                    x = space.x.toFloat(),
                    y = space.y.toFloat(),
                    width = (space.width ?: defaultSize).toFloat(),
                    height = (space.height ?: defaultSize).toFloat()
                ),
                code = areaCode,
                name = spaceName,
                layoutTypeRaw = space.layoutTypeRaw,
                origin = MapAreaOrigin(
                    blockID = space.blockID,
                    blockName = space.blockName,
                    spaceNumber = space.spaceNumber,
                    code = areaCode,
                    name = spaceName
                )
            )
        }
    }
}
