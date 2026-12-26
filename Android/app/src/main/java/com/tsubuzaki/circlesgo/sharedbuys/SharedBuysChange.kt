package com.tsubuzaki.circlesgo.sharedbuys

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

object SharedBuyKind {
    const val ADD_ITEM = 0
    const val SET_STATUS = 1
    const val SET_ASSIGNEE = 2
    const val SET_COST = 3
    const val REMOVE_ITEM = 4
    const val MEMBER_JOINED = 5
    const val RENAME_ITEM = 6

    /** Circle name and space, sent once per circle because guests have no catalog. */
    const val CIRCLE_INFO = 7
    const val MEMBER_KEY = 8
    const val REKEY = 9

    /** The item's photo, as the relay's image ID in text. The bytes live in R2. */
    const val SET_IMAGE = 10

    /** Bluetooth only carries small payloads, so only status flips travel over it. */
    fun travelsOverBluetooth(kind: Int): Boolean = kind == SET_STATUS

    /** An unknown kind is folded as a no-op rather than deferred forever. */
    fun isKnown(kind: Int): Boolean = kind in ADD_ITEM..SET_IMAGE
}

object SharedBuyStatus {
    const val PENDING = 0
    const val BOUGHT = 1
    const val CANCELLED = 2

    fun next(status: Int): Int = when (status) {
        PENDING -> BOUGHT
        BOUGHT -> CANCELLED
        else -> PENDING
    }
}

@Serializable
data class SharedBuyPayload(
    @SerialName("a") val actor: Int,
    @SerialName("k") val kind: Int,
    @SerialName("i") val itemId: String,
    @SerialName("c") val circleId: Int,
    @SerialName("t") val text: String? = null,
    @SerialName("v") val value: Int? = null,
    /** Only CIRCLE_INFO sets it. A separate field, since a circle name may contain any delimiter. */
    @SerialName("s") val space: String? = null,
    /** Lamport clock that orders the fold. Absent on older changes, which order by seq. */
    @SerialName("l") val clock: Long? = null,
    /** Ed25519, base64url. A device's first MEMBER_JOINED pins it for the room. */
    @SerialName("p") val publicKey: String? = null,
    /** Ed25519 over SharedBuysCrypto.signInput, base64url. Absent from older builds. */
    @SerialName("g") val signature: String? = null
)

@Serializable
data class SharedBuyChange(
    val device: String,
    val seq: Long,
    val payload: SharedBuyPayload
) {
    val id: String get() = "$device#$seq"

    val order: Long get() = payload.clock ?: seq
}

/** A circle as the shared log describes it, for a member who cannot look it up. */
data class SharedBuyCircle(
    val id: Int,
    val name: String,
    val space: String?
)

data class SharedBuyItem(
    val id: String,
    val circleId: Int,
    val name: String,
    val cost: Int,
    val status: Int,
    val assignee: Int?,
    val isRemoved: Boolean,
    val lastTouchedBy: Int,
    val imageId: String? = null
)

object SharedBuyFold {

    fun items(changes: List<SharedBuyChange>): List<SharedBuyItem> {
        val byId = mutableMapOf<String, SharedBuyItem>()
        val order = mutableListOf<String>()
        val deferred = mutableMapOf<String, MutableList<SharedBuyChange>>()

        for (change in changes.sortedWith(compareBy({ it.order }, { it.device }))) {
            val payload = change.payload
            when {
                payload.kind == SharedBuyKind.ADD_ITEM -> {
                    if (!byId.containsKey(payload.itemId)) order.add(payload.itemId)
                    byId[payload.itemId] = SharedBuyItem(
                        id = payload.itemId,
                        circleId = payload.circleId,
                        name = payload.text.orEmpty(),
                        cost = payload.value ?: 0,
                        status = SharedBuyStatus.PENDING,
                        assignee = null,
                        isRemoved = false,
                        lastTouchedBy = payload.actor
                    )
                    // Bluetooth can deliver a status flip before the relay delivers its addItem.
                    deferred.remove(payload.itemId)?.forEach { apply(it, byId) }
                }
                // Log metadata, not item mutations, so never deferred.
                payload.kind == SharedBuyKind.MEMBER_JOINED -> Unit
                payload.kind == SharedBuyKind.CIRCLE_INFO -> Unit
                payload.kind == SharedBuyKind.MEMBER_KEY -> Unit
                payload.kind == SharedBuyKind.REKEY -> Unit
                !SharedBuyKind.isKnown(payload.kind) -> Unit
                !byId.containsKey(payload.itemId) ->
                    deferred.getOrPut(payload.itemId) { mutableListOf() }.add(change)
                else -> apply(change, byId)
            }
        }
        return order.mapNotNull { byId[it] }.filter { !it.isRemoved }
    }

    private fun apply(change: SharedBuyChange, byId: MutableMap<String, SharedBuyItem>) {
        val payload = change.payload
        val current = byId[payload.itemId] ?: return
        byId[payload.itemId] = when (payload.kind) {
            SharedBuyKind.SET_STATUS -> current.copy(
                status = payload.value ?: SharedBuyStatus.PENDING,
                lastTouchedBy = payload.actor
            )
            SharedBuyKind.SET_ASSIGNEE ->
                current.copy(assignee = payload.value, lastTouchedBy = payload.actor)
            SharedBuyKind.SET_COST ->
                current.copy(cost = payload.value ?: 0, lastTouchedBy = payload.actor)
            SharedBuyKind.RENAME_ITEM ->
                current.copy(name = payload.text.orEmpty(), lastTouchedBy = payload.actor)
            SharedBuyKind.REMOVE_ITEM -> current.copy(isRemoved = true)
            SharedBuyKind.SET_IMAGE -> current.copy(imageId = payload.text)
            else -> return
        }
    }

    /** A fallback for members with the catalog; for a guest it is the only source. */
    fun circles(changes: List<SharedBuyChange>): Map<Int, SharedBuyCircle> {
        val result = mutableMapOf<Int, SharedBuyCircle>()
        for (change in changes.sortedWith(compareBy({ it.order }, { it.device }))) {
            if (change.payload.kind == SharedBuyKind.CIRCLE_INFO) {
                result[change.payload.circleId] = SharedBuyCircle(
                    id = change.payload.circleId,
                    name = change.payload.text.orEmpty(),
                    space = change.payload.space
                )
            }
        }
        return result
    }

    fun memberKeys(changes: List<SharedBuyChange>): Map<String, ByteArray> {
        val result = mutableMapOf<String, ByteArray>()
        for (change in changes.sortedBy { it.seq }) {
            if (change.payload.kind != SharedBuyKind.MEMBER_KEY) continue
            val key = runCatching { change.payload.text?.fromBase64Url() }.getOrNull() ?: continue
            result[change.device] = key
        }
        return result
    }

    fun deviceActors(changes: List<SharedBuyChange>): Map<String, Int> {
        val result = mutableMapOf<String, Int>()
        for (change in changes.sortedBy { it.seq }) {
            if (change.payload.kind == SharedBuyKind.MEMBER_JOINED) {
                result.putIfAbsent(change.device, change.payload.actor)
            }
        }
        return result
    }

    fun members(changes: List<SharedBuyChange>): Map<Int, String> {
        val result = mutableMapOf<Int, String>()
        for (change in changes.sortedWith(compareBy({ it.order }, { it.device }))) {
            if (change.payload.kind == SharedBuyKind.MEMBER_JOINED) {
                result[change.payload.actor] = change.payload.text.orEmpty()
            }
        }
        return result
    }
}
