package com.tsubuzaki.circlesgo.customevents.sharing

import android.content.Context
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.CustomEventGalleryEntry
import com.tsubuzaki.circlesgo.customevents.CustomEventLink
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysAttestation
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysCrypto
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysRelays
import com.tsubuzaki.circlesgo.sharedbuys.toBase64Url
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonObjectBuilder
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL

/** Uploads, downloads and withdraws maps. Every failure is a [CustomEventException]. */
class MapRelayClient(
    baseUrl: String,
    private val evidence: suspend (scope: String, claim: ByteArray) -> JsonObject?
) {
    constructor(context: Context) : this(
        SharedBuysRelays.baseUrl(context),
        { scope, claim -> SharedBuysAttestation.evidence(context.applicationContext, scope, claim) }
    )

    private val baseUrl = if (baseUrl.startsWith("ws")) "http" + baseUrl.removePrefix("ws") else baseUrl

    val galleryUrl: String get() = "$baseUrl/g"

    fun url(link: CustomEventLink): String = "$baseUrl/m/${link.id}#${link.keyBase64}"

    suspend fun upload(file: ByteArray, existing: CustomEventLink?): CustomEventLink {
        val address = MapLinkAddress(
            id = existing?.id ?: MapLinkAddress.newID(),
            key = existing?.keyBase64?.takeIf(MapLinkAddress::isValidKey) ?: MapLinkAddress.newKey()
        )
        val owner = existing?.ownerToken ?: newOwnerToken()
        val sealed = withContext(Dispatchers.Default) { address.seal(file) }
        if (sealed.size > MAX_LINK_BYTES) throw CustomEventException(Reason.LINK_TOO_LARGE)
        val expires = System.currentTimeMillis() / 1000L + LINK_TTL_SECONDS
        send("PUT", "m/${address.id}", DROP, sealed) {
            put("op", "put")
            put("o", owner)
            put("n", sealed.size)
            put("e", expires)
        }
        return CustomEventLink(address.id, address.key, owner, expires * 1000L)
    }

    suspend fun download(address: MapLinkAddress): ByteArray {
        val sealed = send("GET", "m/${address.id}", DROP) { put("op", "get") }
        return withContext(Dispatchers.Default) { address.open(sealed) }
    }

    /** Returns only once the map is gone from the relay. */
    suspend fun delete(link: CustomEventLink) = withdraw("m/${link.id}", DROP, link.ownerToken)

    /** Returns only once the listing is gone from the relay. */
    suspend fun withdraw(entry: CustomEventGalleryEntry) = withdraw("g/${entry.id}", GALLERY, entry.ownerToken)

    suspend fun publish(
        listing: ByteArray,
        source: String,
        eventDate: String,
        existing: CustomEventGalleryEntry?
    ): CustomEventGalleryEntry {
        val id = existing?.id ?: MapLinkAddress.newID()
        val owner = existing?.ownerToken ?: newOwnerToken()
        send("PUT", "g/$id", GALLERY, listing) {
            put("op", "put")
            put("o", owner)
            put("n", listing.size)
        }
        return CustomEventGalleryEntry(id = id, ownerToken = owner, source = source, eventDate = eventDate)
    }

    suspend fun galleryStatus(entry: CustomEventGalleryEntry): String {
        val response = send("GET", "g/${entry.id}", GALLERY) {
            put("op", "get")
            put("o", entry.ownerToken)
        }
        return field(response, "status") ?: throw CustomEventException(Reason.LINK_UNAVAILABLE)
    }

    suspend fun galleryMap(id: String): SharedMapManifest {
        val response = accepted(request("GET", "g/$id.json", emptyMap(), null))
        return SharedMapPackage.manifest(response.decodeToString()).also(SharedMapPackage::validate)
    }

    private suspend fun withdraw(path: String, route: Route, owner: String) {
        try {
            send("DELETE", path, route) {
                put("op", "del")
                put("o", owner)
            }
        } catch (e: CustomEventException) {
            if (e.reason != Reason.LINK_NOT_FOUND) throw e
        }
    }

    private suspend fun send(
        method: String,
        path: String,
        route: Route,
        body: ByteArray? = null,
        fields: JsonObjectBuilder.() -> Unit
    ): ByteArray {
        val claim = buildJsonObject {
            put("t", route.type)
            put("ts", System.currentTimeMillis() / 1000L)
            fields()
        }.toString().toByteArray()
        val headers = buildMap {
            put(route.header, claim.toBase64Url())
            evidence(path, claim)?.let { put("X-Circles-Attest", it.toString().toByteArray().toBase64Url()) }
        }
        return accepted(request(method, path, headers, body))
    }

    private suspend fun request(
        method: String,
        path: String,
        headers: Map<String, String>,
        body: ByteArray?
    ): Response = withContext(Dispatchers.IO) {
        try {
            val connection = URL("$baseUrl/$path").openConnection() as HttpURLConnection
            try {
                connection.requestMethod = method
                connection.connectTimeout = 15_000
                connection.readTimeout = 30_000
                connection.useCaches = false
                headers.forEach(connection::setRequestProperty)
                if (body != null) {
                    connection.doOutput = true
                    connection.setRequestProperty("Content-Type", "application/octet-stream")
                    connection.setFixedLengthStreamingMode(body.size)
                    connection.outputStream.use { it.write(body) }
                }
                val status = connection.responseCode
                val stream = if (status < 400) connection.inputStream else connection.errorStream
                Response(status, stream?.use { it.readAtMost(MAX_LINK_BYTES) } ?: ByteArray(0))
            } finally {
                connection.disconnect()
            }
        } catch (e: IOException) {
            throw CustomEventException(Reason.LINK_UNAVAILABLE, e)
        }
    }

    /** A 404 only means the map is gone when the relay itself says so, not when a route is missing. */
    private fun accepted(response: Response): ByteArray {
        val reason = when (response.status) {
            200, 204 -> return response.body
            403 -> Reason.LINK_UNSUPPORTED
            404 -> if (field(response.body, "c") == "unknown") Reason.LINK_NOT_FOUND else Reason.LINK_UNAVAILABLE
            413 -> Reason.LINK_TOO_LARGE
            else -> Reason.LINK_UNAVAILABLE
        }
        throw CustomEventException(reason)
    }

    private fun field(body: ByteArray, name: String): String? = runCatching {
        Json.parseToJsonElement(body.decodeToString()).jsonObject[name]?.jsonPrimitive?.contentOrNull
    }.getOrNull()

    private fun InputStream.readAtMost(limit: Int): ByteArray {
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(64 * 1024)
        while (true) {
            val count = read(buffer)
            if (count < 0) return output.toByteArray()
            output.write(buffer, 0, count)
            if (output.size() > limit) throw IOException("response too large")
        }
    }

    private fun newOwnerToken(): String = SharedBuysCrypto.randomNonce(32).toBase64Url()

    private class Response(val status: Int, val body: ByteArray)

    private class Route(val type: String, val header: String)

    companion object {
        const val MAX_LINK_BYTES = 10 * 1024 * 1024
        private const val LINK_TTL_SECONDS = 30L * 24L * 60L * 60L
        private val DROP = Route("drop", "X-Circles-Drop")
        private val GALLERY = Route("gallery", "X-Circles-Gallery")
    }
}
