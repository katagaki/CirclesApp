package com.tsubuzaki.circlesgo.customevents

import android.graphics.Bitmap
import android.net.Uri
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.customevents.sharing.MapLinkAddress
import kotlinx.serialization.Serializable
import java.util.UUID

@Serializable
data class CustomEvent(
    val id: String = UUID.randomUUID().toString(),
    val eventNumber: Int,
    val name: String,
    val days: List<CustomDay> = emptyList(),
    val maps: List<CustomMap> = emptyList(),
    val circles: List<CustomCircle> = emptyList(),
    val nextMapID: Int = 1,
    val nextBlockID: Int = 1,
    val nextCircleID: Int = 1,
    val shareID: String? = null,
    val revision: Int? = 1,
    val importedRevision: Int? = null,
    val sharedLink: CustomEventLink? = null,
    val galleryEntry: CustomEventGalleryEntry? = null
) {
    val isPublished: Boolean
        get() = galleryEntry != null || sharedLink?.isExpired == false

    fun isSharedAs(id: String): Boolean = (shareID ?: this.id).equals(id, ignoreCase = true)

    fun advancingNextIDs(): CustomEvent {
        val maxMapId = maps.maxOfOrNull { it.id } ?: 0
        val maxCircleId = circles.maxOfOrNull { it.id } ?: 0
        val maxBlockId = maxOf(
            maps.flatMap { it.spaces }.maxOfOrNull { it.blockID } ?: 0,
            circles.maxOfOrNull { it.blockID } ?: 0
        )
        return copy(
            nextMapID = maxOf(nextMapID, maxMapId + 1),
            nextCircleID = maxOf(nextCircleID, maxCircleId + 1),
            nextBlockID = maxOf(nextBlockID, maxBlockId + 1)
        )
    }
}

@Serializable
data class CustomDay(
    val id: Int,
    val label: String,
    val epochMillis: Long = System.currentTimeMillis()
)

@Serializable
data class CustomMap(
    val id: Int,
    val dayID: Int,
    val hallName: String,
    val filename: String,
    val imageWidth: Int,
    val imageHeight: Int,
    val spaceSize: Int,
    val supportsSubspaces: Boolean = true,
    val spaces: List<CustomMapSpace> = emptyList()
)

@Serializable
data class CustomMapSpace(
    val blockID: Int,
    val blockName: String,
    val spaceNumber: Int,
    val name: String? = null,
    val x: Int,
    val y: Int,
    val width: Int? = null,
    val height: Int? = null,
    val layoutTypeRaw: Int = 0
) {
    val id: String get() = "$blockID-$spaceNumber"

    val displayName: String
        get() = formatSpaceCode(blockName, spaceNumber)

    val subtitle: String?
        get() = if (name == displayName) null else name
}

@Serializable
data class CustomCircle(
    val id: Int,
    val dayID: Int,
    val mapID: Int,
    val blockID: Int,
    val blockName: String,
    val spaceNumber: Int,
    val spaceNumberSuffix: Int = -1,
    val circleName: String,
    val penName: String = "",
    val descriptionText: String = "",
    val memo: String = "",
    val colorRawValue: Int = WebCatalogColor.ORANGE.value,
    val cutImageFilename: String? = null,
    val urlString: String = "",
    val twitterURLString: String = "",
    val pixivURLString: String = "",
    val sourceID: Int? = null
) {
    val color: WebCatalogColor
        get() = WebCatalogColor.fromValue(colorRawValue).takeIf { it != WebCatalogColor.UNCOLORED }
            ?: WebCatalogColor.ORANGE

    val formattedSpaceName: String
        get() {
            val suffix = when (spaceNumberSuffix) {
                0 -> "a"
                1 -> "b"
                2 -> "c"
                else -> ""
            }
            return "${formatSpaceCode(blockName, spaceNumber)}$suffix"
        }
}

@Serializable
data class CustomEventLink(
    val id: String,
    val keyBase64: String,
    val ownerToken: String,
    val expiresAtMillis: Long
) {
    val isExpired: Boolean get() = expiresAtMillis <= System.currentTimeMillis()
}

@Serializable
data class CustomEventGalleryEntry(
    val id: String,
    val ownerToken: String,
    val status: String = "pending",
    val source: String = "",
    val eventDate: String? = null
)

data class CustomSpaceSelection(
    val eventID: String,
    val mapID: Int,
    val dayID: Int,
    val blockID: Int,
    val blockName: String,
    val spaceNumber: Int,
    val spaceNumberSuffix: Int = -1
)

/** One page to import. Its spaces are positioned on the bitmap [loadImage] returns. */
data class ImportedMapPage(
    val loadImage: suspend () -> Bitmap,
    val dayID: Int,
    val dayLabel: String,
    val dayMillis: Long = System.currentTimeMillis(),
    val hallName: String,
    val supportsSubspaces: Boolean = true,
    val spaceSize: Int = 40,
    val spaces: List<CustomMapSpace> = emptyList()
)

data class AddCircleRequest(
    val id: String = UUID.randomUUID().toString(),
    val preselectedSpace: CustomSpaceSelection? = null,
    val editingCircle: CustomCircle? = null
)

data class MapEditRequest(
    val eventID: String,
    val mapID: Int
)

sealed interface SharedMapImportRequest {
    data class FileUri(val uri: Uri) : SharedMapImportRequest
    data class MapLink(val address: MapLinkAddress) : SharedMapImportRequest
    data class Gallery(val id: String) : SharedMapImportRequest
}

fun formatSpaceCode(block: String, number: Int): String {
    val trimmed = block.trim()
    if (number <= 0) return trimmed.ifEmpty { "?" }
    val numText = if (number < 10) "0$number" else "$number"
    return if (trimmed.isEmpty() || trimmed == "?") numText else "$trimmed$numText"
}
