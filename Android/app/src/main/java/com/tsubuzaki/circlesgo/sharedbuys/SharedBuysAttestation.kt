package com.tsubuzaki.circlesgo.sharedbuys

import android.content.Context
import com.google.android.gms.tasks.Task
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.StandardIntegrityException
import com.google.android.play.core.integrity.StandardIntegrityManager.PrepareIntegrityTokenRequest
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityTokenProvider
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityTokenRequest
import com.google.android.play.core.integrity.model.StandardIntegrityErrorCode
import com.tsubuzaki.circlesgo.BuildConfig
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/** The token provider goes stale after about an hour. */
object SharedBuysAttestation {

    private val mutex = Mutex()
    private var provider: StandardIntegrityTokenProvider? = null

    /** Whether the last missing evidence came from an outage that a later try can get past. */
    @Volatile
    var isTemporarilyUnavailable = false
        private set

    suspend fun evidence(context: Context, roomId: String, hello: ByteArray): JsonObject? {
        isTemporarilyUnavailable = false
        val project = BuildConfig.PLAY_PROJECT_NUMBER.toLongOrNull() ?: return null
        val hash = SharedBuysCrypto.requestHash(roomId, hello)
        val token = token(context, project, hash) ?: return null
        return buildJsonObject {
            put("t", "playintegrity")
            put("tk", token)
        }
    }

    /** Forgets the warmed-up provider, so the next hello prepares a fresh one. */
    suspend fun invalidate() {
        mutex.withLock { provider = null }
    }

    private suspend fun token(context: Context, project: Long, hash: String): String? {
        repeat(2) {
            val holder = mutex.withLock {
                provider ?: prepare(context, project)?.also { prepared -> provider = prepared }
            } ?: return null
            val request = StandardIntegrityTokenRequest.builder().setRequestHash(hash).build()
            val token = runCatching { holder.request(request).awaitResult().token() }
                .onFailure(::noteFailure).getOrNull()
            if (token != null) return token
            mutex.withLock { if (provider === holder) provider = null }
        }
        return null
    }

    private suspend fun prepare(context: Context, project: Long): StandardIntegrityTokenProvider? {
        val manager = runCatching { IntegrityManagerFactory.createStandard(context.applicationContext) }
            .getOrNull() ?: return null
        val request = PrepareIntegrityTokenRequest.builder().setCloudProjectNumber(project).build()
        return runCatching { manager.prepareIntegrityToken(request).awaitResult() }.onFailure(::noteFailure).getOrNull()
    }

    private fun noteFailure(error: Throwable) {
        isTemporarilyUnavailable = (error as? StandardIntegrityException)?.errorCode in TEMPORARY_ERRORS
    }

    private val TEMPORARY_ERRORS = setOf(
        StandardIntegrityErrorCode.NETWORK_ERROR,
        StandardIntegrityErrorCode.TOO_MANY_REQUESTS,
        StandardIntegrityErrorCode.CANNOT_BIND_TO_SERVICE,
        StandardIntegrityErrorCode.GOOGLE_SERVER_UNAVAILABLE,
        StandardIntegrityErrorCode.CLIENT_TRANSIENT_ERROR,
        StandardIntegrityErrorCode.INTEGRITY_TOKEN_PROVIDER_INVALID,
        StandardIntegrityErrorCode.INTERNAL_ERROR
    )
}

private suspend fun <T> Task<T>.awaitResult(): T = suspendCancellableCoroutine { continuation ->
    addOnSuccessListener { continuation.resume(it) }
    addOnFailureListener { continuation.resumeWithException(it) }
}
