package com.tsubuzaki.circlesgo.sharedbuys

import android.content.Context
import android.util.Log
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** CI writes Relays.json; without it, 10.0.2.2 is the emulator's alias for the host. */
object SharedBuysRelays {

    private const val TAG = "SharedBuysRelays"
    private const val ASSET = "Relays.json"

    const val SHARED_BUYS = "sharedBuys"
    const val DEVELOPMENT_BASE_URL = "ws://10.0.2.2:8787"

    private val json = Json { ignoreUnknownKeys = true }

    fun baseUrl(context: Context, featureId: String = SHARED_BUYS): String {
        val configured = runCatching {
            context.assets.open(ASSET).bufferedReader().use { it.readText() }
        }.mapCatching { text ->
            json.parseToJsonElement(text).jsonObject[featureId]?.jsonPrimitive?.content
        }.onFailure {
            Log.i(TAG, "no relay configured for $featureId, using the development relay")
        }.getOrNull()

        return if (configured.isNullOrBlank()) DEVELOPMENT_BASE_URL else webSocketScheme(configured)
    }

    fun webSocketScheme(baseUrl: String): String = when {
        baseUrl.startsWith("https://") -> "wss://" + baseUrl.removePrefix("https://")
        baseUrl.startsWith("http://") -> "ws://" + baseUrl.removePrefix("http://")
        else -> baseUrl
    }.trimEnd('/')
}
