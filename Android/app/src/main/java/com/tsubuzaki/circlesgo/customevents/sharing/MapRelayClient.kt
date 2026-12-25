package com.tsubuzaki.circlesgo.customevents.sharing

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Base64
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.CustomEventGalleryEntry
import com.tsubuzaki.circlesgo.customevents.CustomEventLink
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysAttestation
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import java.io.ByteArrayInputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

object MapRelayClient {

    private const val RELAY_BASE = "https://circles.ktgk.app"
    private const val DROP_TTL_SECONDS = 30L * 24L * 60L * 60L
    private val random = SecureRandom()
    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }

    fun shareLinkUrl(link: CustomEventLink): String =
        "$RELAY_BASE/m/${link.id}#${link.keyBase64}"

    fun galleryUrl(entry: CustomEventGalleryEntry): String =
        "$RELAY_BASE/gallery/${entry.id}"

    suspend fun uploadMapLink(
        context: Context,
        event: CustomEvent,
        includesCircles: Boolean,
        mapImagesDir: File,
        cutImagesDir: File,
        existing: CustomEventLink?
    ): CustomEventLink = withContext(Dispatchers.IO) {
        val id = existing?.id ?: randomHex(16)
        val keyBytes = existing?.keyBase64?.let { b64UrlDecode(it) } ?: randomBytes(32)
        val ownerBytes = existing?.ownerToken?.let { b64UrlDecode(it) } ?: randomBytes(32)
        val keyB64 = b64UrlEncode(keyBytes)
        val ownerB64 = b64UrlEncode(ownerBytes)

        val zipBytes = SharedMapPackage.writeBytes(event, includesCircles, mapImagesDir, cutImagesDir)
        val encrypted = encryptAesGcm(zipBytes, keyBytes)
        val nowSec = System.currentTimeMillis() / 1000L
        val expiresSec = nowSec + DROP_TTL_SECONDS

        val claim = buildJsonObject {
            put("t", "drop")
            put("op", "put")
            put("ts", nowSec)
            put("o", ownerB64)
            put("n", encrypted.size)
            put("e", expiresSec)
        }
        val claimBytes = claim.toString().toByteArray()
        val attest = SharedBuysAttestation.evidence(context, "m/$id", claimBytes)

        val response = executeRequest(
            method = "PUT",
            url = "$RELAY_BASE/m/$id",
            claimHeader = "X-Circles-Drop",
            claimBytes = claimBytes,
            attest = attest,
            body = encrypted,
            contentType = "application/octet-stream"
        )
        if (response.code !in 200..299) {
            throw IllegalStateException("Upload failed (HTTP ${response.code})")
        }
        CustomEventLink(
            id = id,
            keyBase64 = keyB64,
            ownerToken = ownerB64,
            expiresAtMillis = expiresSec * 1000L
        )
    }

    suspend fun downloadMapLink(
        context: Context,
        id: String,
        keyBase64: String
    ): SharedMapPackage = withContext(Dispatchers.IO) {
        val nowSec = System.currentTimeMillis() / 1000L
        val claim = buildJsonObject {
            put("t", "drop")
            put("op", "get")
            put("ts", nowSec)
        }
        val claimBytes = claim.toString().toByteArray()
        val attest = SharedBuysAttestation.evidence(context, "m/$id", claimBytes)

        val response = executeRequest(
            method = "GET",
            url = "$RELAY_BASE/m/$id",
            claimHeader = "X-Circles-Drop",
            claimBytes = claimBytes,
            attest = attest
        )
        if (response.code !in 200..299) {
            throw IllegalStateException("Download failed (HTTP ${response.code})")
        }
        val keyBytes = b64UrlDecode(keyBase64)
        val zipBytes = decryptAesGcm(response.body, keyBytes)
        SharedMapPackage.read(ByteArrayInputStream(zipBytes))
    }

    suspend fun deleteMapLink(context: Context, link: CustomEventLink): Unit = withContext(Dispatchers.IO) {
        val nowSec = System.currentTimeMillis() / 1000L
        val claim = buildJsonObject {
            put("t", "drop")
            put("op", "del")
            put("ts", nowSec)
            put("o", link.ownerToken)
        }
        val claimBytes = claim.toString().toByteArray()
        val attest = SharedBuysAttestation.evidence(context, "m/${link.id}", claimBytes)
        executeRequest(
            method = "DELETE",
            url = "$RELAY_BASE/m/${link.id}",
            claimHeader = "X-Circles-Drop",
            claimBytes = claimBytes,
            attest = attest
        )
    }

    suspend fun publishToGallery(
        context: Context,
        event: CustomEvent,
        sourceUrl: String,
        eventDateIso: String,
        mapImagesDir: File,
        existing: CustomEventGalleryEntry?
    ): CustomEventGalleryEntry = withContext(Dispatchers.IO) {
        val id = existing?.id ?: randomHex(16)
        val ownerB64 = existing?.ownerToken ?: b64UrlEncode(randomBytes(32))

        val base = SharedMapManifest.fromEvent(event, includesCircles = false)
        val galleryMaps = event.maps.zip(base.maps).mapNotNull { (customMap, entry) ->
            if (customMap.spaces.isEmpty()) return@mapNotNull null
            val file = File(mapImagesDir, "${customMap.filename}.png")
            val bmp = BitmapFactory.decodeFile(file.absolutePath) ?: return@mapNotNull null
            val fp = MapFingerprint.fromBitmap(bmp)
            bmp.recycle()
            entry.copy(image = "", fingerprint = fp.encoded)
        }
        require(galleryMaps.isNotEmpty()) { "At least one map with spaces is required" }

        val manifest = base.copy(
            maps = galleryMaps,
            source = sourceUrl.trim(),
            eventDate = eventDateIso
        )
        val bodyBytes = json.encodeToString(SharedMapManifest.serializer(), manifest).toByteArray()

        val nowSec = System.currentTimeMillis() / 1000L
        val claim = buildJsonObject {
            put("t", "gallery")
            put("op", "put")
            put("ts", nowSec)
            put("o", ownerB64)
            put("n", bodyBytes.size)
        }
        val claimBytes = claim.toString().toByteArray()
        val attest = SharedBuysAttestation.evidence(context, "g/$id", claimBytes)

        val response = executeRequest(
            method = "PUT",
            url = "$RELAY_BASE/gallery/$id",
            claimHeader = "X-Circles-Gallery",
            claimBytes = claimBytes,
            attest = attest,
            body = bodyBytes,
            contentType = "application/json"
        )
        if (response.code !in 200..299) {
            throw IllegalStateException("Publish failed (HTTP ${response.code})")
        }
        CustomEventGalleryEntry(id = id, ownerToken = ownerB64, status = "pending")
    }

    suspend fun withdrawFromGallery(context: Context, entry: CustomEventGalleryEntry): Unit =
        withContext(Dispatchers.IO) {
            val nowSec = System.currentTimeMillis() / 1000L
            val claim = buildJsonObject {
                put("t", "gallery")
                put("op", "del")
                put("ts", nowSec)
                put("o", entry.ownerToken)
            }
            val claimBytes = claim.toString().toByteArray()
            val attest = SharedBuysAttestation.evidence(context, "g/${entry.id}", claimBytes)
            executeRequest(
                method = "DELETE",
                url = "$RELAY_BASE/gallery/${entry.id}",
                claimHeader = "X-Circles-Gallery",
                claimBytes = claimBytes,
                attest = attest
            )
        }

    suspend fun fetchGalleryStatus(context: Context, entry: CustomEventGalleryEntry): String? =
        withContext(Dispatchers.IO) {
            val nowSec = System.currentTimeMillis() / 1000L
            val claim = buildJsonObject {
                put("t", "gallery")
                put("op", "get")
                put("ts", nowSec)
                put("o", entry.ownerToken)
            }
            val claimBytes = claim.toString().toByteArray()
            val attest = SharedBuysAttestation.evidence(context, "g/${entry.id}", claimBytes)
            val response = executeRequest(
                method = "GET",
                url = "$RELAY_BASE/gallery/${entry.id}",
                claimHeader = "X-Circles-Gallery",
                claimBytes = claimBytes,
                attest = attest
            )
            if (response.code !in 200..299) return@withContext null
            val obj = runCatching {
                json.decodeFromString(JsonObject.serializer(), response.body.decodeToString())
            }.getOrNull() ?: return@withContext null
            obj["status"]?.jsonPrimitive?.content
        }

    suspend fun fetchGalleryMap(id: String): SharedMapManifest = withContext(Dispatchers.IO) {
        val conn = URL("$RELAY_BASE/gallery/$id.json").openConnection() as HttpURLConnection
        conn.requestMethod = "GET"
        conn.connectTimeout = 10_000
        conn.readTimeout = 15_000
        try {
            if (conn.responseCode !in 200..299) {
                throw IllegalStateException("Map not found (HTTP ${conn.responseCode})")
            }
            val text = conn.inputStream.bufferedReader().readText()
            json.decodeFromString(SharedMapManifest.serializer(), text)
        } finally {
            conn.disconnect()
        }
    }

    fun matchOfficialPages(
        manifest: SharedMapManifest,
        candidateBitmaps: List<Bitmap>
    ): Map<Int, Bitmap> {
        val pageFingerprints = candidateBitmaps.map { MapFingerprint.fromBitmap(it) }
        val matched = mutableMapOf<Int, Bitmap>()
        for (map in manifest.maps) {
            val targetFp = map.fingerprint?.let { MapFingerprint.decode(it) } ?: continue
            var bestIdx = -1
            var bestScore = MapFingerprint.MINIMUM_SIMILARITY
            pageFingerprints.forEachIndexed { idx, fp ->
                val score = fp.similarity(targetFp)
                if (score >= bestScore) {
                    bestScore = score
                    bestIdx = idx
                }
            }
            if (bestIdx >= 0) {
                matched[map.id] = candidateBitmaps[bestIdx]
            }
        }
        return matched
    }

    private data class HttpResult(val code: Int, val body: ByteArray)

    private fun executeRequest(
        method: String,
        url: String,
        claimHeader: String,
        claimBytes: ByteArray,
        attest: JsonObject?,
        body: ByteArray? = null,
        contentType: String? = null
    ): HttpResult {
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.requestMethod = method
        conn.connectTimeout = 15_000
        conn.readTimeout = 30_000
        conn.setRequestProperty(claimHeader, b64UrlEncode(claimBytes))
        if (attest != null) {
            conn.setRequestProperty("X-Circles-Attest", b64UrlEncode(attest.toString().toByteArray()))
        }
        if (body != null) {
            conn.doOutput = true
            conn.setFixedLengthStreamingMode(body.size)
            contentType?.let { conn.setRequestProperty("Content-Type", it) }
            conn.outputStream.use { it.write(body) }
        }
        return try {
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val bytes = stream?.use { it.readBytes() } ?: ByteArray(0)
            HttpResult(code, bytes)
        } finally {
            conn.disconnect()
        }
    }

    private fun encryptAesGcm(plaintext: ByteArray, key: ByteArray): ByteArray {
        val iv = randomBytes(12)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, SecretKeySpec(key, "AES"), GCMParameterSpec(128, iv))
        val ciphertext = cipher.doFinal(plaintext)
        return iv + ciphertext
    }

    private fun decryptAesGcm(combined: ByteArray, key: ByteArray): ByteArray {
        require(combined.size > 28) { "Invalid encrypted payload" }
        val iv = combined.copyOfRange(0, 12)
        val ciphertext = combined.copyOfRange(12, combined.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, SecretKeySpec(key, "AES"), GCMParameterSpec(128, iv))
        return cipher.doFinal(ciphertext)
    }

    private fun randomBytes(size: Int): ByteArray = ByteArray(size).also { random.nextBytes(it) }

    private fun randomHex(byteCount: Int): String =
        randomBytes(byteCount).joinToString("") { "%02x".format(it) }

    private fun b64UrlEncode(bytes: ByteArray): String =
        Base64.encodeToString(bytes, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)

    private fun b64UrlDecode(encoded: String): ByteArray =
        Base64.decode(encoded, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
}
