package com.tsubuzaki.circlesgo.sharedbuys

import java.nio.ByteBuffer
import java.util.UUID
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

object SharedBuysProfile {

    val SERVICE_UUID: UUID = UUID.fromString("A7C1F2E0-5B3D-4E8A-9F16-3C2D8E4B7A90")
    val INBOX_UUID: UUID = UUID.fromString("A7C1F2E1-5B3D-4E8A-9F16-3C2D8E4B7A90")
    val OUTBOX_UUID: UUID = UUID.fromString("A7C1F2E2-5B3D-4E8A-9F16-3C2D8E4B7A90")

    const val ADVERTISEMENT_WINDOW_SECONDS = 900L
    const val MAX_PAYLOAD_PER_CHUNK = 160
    const val FRAME_MAGIC: Byte = 0x01
    const val ADVERTISEMENT_LENGTH = 6
    const val FRAME_HEADER_LENGTH = 4
    const val DEFAULT_ATT_MTU = 23

    /** Three bytes of the MTU belong to the ATT write header. */
    fun payloadLimit(mtu: Int): Int =
        maxOf(1, minOf(MAX_PAYLOAD_PER_CHUNK, mtu - 3 - FRAME_HEADER_LENGTH))

    fun window(epochSeconds: Long = System.currentTimeMillis() / 1000): Long =
        epochSeconds / ADVERTISEMENT_WINDOW_SECONDS

    fun sessionTag(sessionKey: ByteArray, window: Long = window()): ByteArray {
        val input = ByteBuffer.allocate(3 + 8).put("ble".toByteArray()).putLong(window).array()
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(sessionKey, "HmacSHA256"))
        return mac.doFinal(input).copyOf(2)
    }

    fun acceptedTags(sessionKey: ByteArray, window: Long = window()): List<ByteArray> =
        listOf(window - 1, window, window + 1).map { sessionTag(sessionKey, it) }

    /** The rolling tag scopes discovery to this room without making a device trackable. */
    fun advertisement(sessionKey: ByteArray, digest: ByteArray): ByteArray =
        (sessionTag(sessionKey) + digest.copyOf(4)).copyOf(ADVERTISEMENT_LENGTH)

    /** Reads the advertisement out of whichever field the peer's platform could use. */
    fun advertisement(serviceData: ByteArray?, localName: String?): ByteArray? {
        if (serviceData != null && serviceData.size == ADVERTISEMENT_LENGTH) return serviceData
        if (localName == null || localName.length != ADVERTISEMENT_LENGTH * 2) return null
        return runCatching { localName.fromHex() }.getOrNull()
            ?.takeIf { it.size == ADVERTISEMENT_LENGTH }
    }

    fun digest(advertisement: ByteArray): ByteArray = advertisement.copyOfRange(2, advertisement.size)
}

/** Mutual proof of the room key. The two MAC labels differ so an answer cannot be reflected. */
object SharedBuysHandshake {

    const val CHALLENGE_MAGIC: Byte = 0x03
    const val RESPONSE_MAGIC: Byte = 0x04
    const val CONFIRM_MAGIC: Byte = 0x05
    const val NONCE_LENGTH = 8
    const val MAC_LENGTH = 8

    sealed interface Frame {
        class Challenge(val nonce: ByteArray) : Frame
        class Response(val nonce: ByteArray, val mac: ByteArray) : Frame
        class Confirm(val mac: ByteArray) : Frame
    }

    fun key(sessionKey: ByteArray): ByteArray =
        SharedBuysCrypto.derive(SharedBuysCrypto.HANDSHAKE_INFO, sessionKey)

    fun nonce(): ByteArray = SharedBuysCrypto.randomNonce(NONCE_LENGTH)

    fun challenge(nonce: ByteArray): ByteArray = byteArrayOf(CHALLENGE_MAGIC) + nonce

    fun response(challenge: ByteArray, nonce: ByteArray, key: ByteArray): ByteArray =
        byteArrayOf(RESPONSE_MAGIC) + nonce + mac("resp", challenge, nonce, key)

    fun confirm(challenge: ByteArray, response: ByteArray, key: ByteArray): ByteArray =
        byteArrayOf(CONFIRM_MAGIC) + mac("conf", challenge, response, key)

    fun verifiesResponse(mac: ByteArray, challenge: ByteArray, response: ByteArray, key: ByteArray): Boolean =
        java.security.MessageDigest.isEqual(mac, mac("resp", challenge, response, key))

    fun verifiesConfirm(mac: ByteArray, challenge: ByteArray, response: ByteArray, key: ByteArray): Boolean =
        java.security.MessageDigest.isEqual(mac, mac("conf", challenge, response, key))

    /** Reads a handshake frame, told apart from chunk frames (0x01) by first byte and exact length. */
    fun parse(frame: ByteArray): Frame? {
        if (frame.isEmpty()) return null
        return when {
            frame[0] == CHALLENGE_MAGIC && frame.size == 1 + NONCE_LENGTH ->
                Frame.Challenge(frame.copyOfRange(1, frame.size))
            frame[0] == RESPONSE_MAGIC && frame.size == 1 + NONCE_LENGTH + MAC_LENGTH ->
                Frame.Response(
                    frame.copyOfRange(1, 1 + NONCE_LENGTH),
                    frame.copyOfRange(1 + NONCE_LENGTH, frame.size)
                )
            frame[0] == CONFIRM_MAGIC && frame.size == 1 + MAC_LENGTH ->
                Frame.Confirm(frame.copyOfRange(1, frame.size))
            else -> null
        }
    }

    private fun mac(label: String, challenge: ByteArray, response: ByteArray, key: ByteArray): ByteArray =
        SharedBuysCrypto.hmac(key, label.toByteArray() + challenge + response).copyOf(MAC_LENGTH)
}

object SharedBuysDigest {

    fun value(vector: Map<String, Long>): UInt {
        var hash = 2166136261u
        for (key in vector.keys.sorted()) {
            for (byte in key.toByteArray()) {
                hash = (hash xor (byte.toUByte().toUInt())) * 16777619u
            }
            val seq = (vector[key] ?: 0L).toUInt()
            for (shift in 0 until 32 step 8) {
                hash = (hash xor ((seq shr shift) and 0xFFu)) * 16777619u
            }
        }
        return hash
    }

    fun bytes(vector: Map<String, Long>): ByteArray {
        val hash = value(vector)
        return byteArrayOf(
            ((hash shr 24) and 0xFFu).toByte(),
            ((hash shr 16) and 0xFFu).toByte(),
            ((hash shr 8) and 0xFFu).toByte(),
            (hash and 0xFFu).toByte()
        )
    }
}

object SharedBuysFraming {

    /** limit is the size the link negotiated; anything larger is silently truncated. */
    fun chunks(
        payload: ByteArray,
        messageId: Byte,
        limit: Int = SharedBuysProfile.MAX_PAYLOAD_PER_CHUNK
    ): List<ByteArray> {
        if (payload.isEmpty() || limit <= 0) return emptyList()
        val slices = payload.toList().chunked(limit)
        // The chunk index and count are single bytes.
        if (slices.size > 255) return emptyList()
        val count = slices.size.toByte()
        return slices.mapIndexed { index, slice ->
            ByteBuffer.allocate(4 + slice.size)
                .put(SharedBuysProfile.FRAME_MAGIC)
                .put(messageId)
                .put(index.toByte())
                .put(count)
                .put(slice.toByteArray())
                .array()
        }
    }

    /** Bounded and expiring, since message ids wrap at 256. */
    class Reassembler {
        private class Partial(val count: Int) {
            val parts = mutableMapOf<Int, ByteArray>()
            var touched = 0L
        }

        private val buffers = mutableMapOf<Byte, Partial>()

        fun accept(frame: ByteArray, now: Long = System.currentTimeMillis()): ByteArray? {
            if (frame.size <= 4 || frame[0] != SharedBuysProfile.FRAME_MAGIC) return null
            val messageId = frame[1]
            val index = frame[2].toUByte().toInt()
            val count = frame[3].toUByte().toInt()
            if (count == 0 || index >= count) return null

            buffers.entries.removeAll { now - it.value.touched >= LIFETIME_MS }
            // A different chunk count under a known id means the id was reused rather
            // than continued, so the old parts are stale.
            var partial = buffers[messageId]
            if (partial == null || partial.count != count) {
                partial = Partial(count)
                buffers[messageId] = partial
            }
            partial.parts[index] = frame.copyOfRange(4, frame.size)
            partial.touched = now

            if (partial.parts.size != count) {
                if (buffers.size > MAX_PARTIALS) {
                    buffers.minByOrNull { it.value.touched }?.let { buffers.remove(it.key) }
                }
                return null
            }
            buffers.remove(messageId)
            val output = ByteArray(partial.parts.values.sumOf { it.size })
            var at = 0
            for (position in 0 until count) {
                val part = partial.parts[position] ?: return null
                part.copyInto(output, at)
                at += part.size
            }
            return output
        }

        companion object {
            const val MAX_PARTIALS = 4
            const val LIFETIME_MS = 10_000L
        }
    }
}
