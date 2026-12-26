package com.tsubuzaki.circlesgo.customevents.sharing

import android.net.Uri
import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.sharedbuys.SharedBuysCrypto
import com.tsubuzaki.circlesgo.sharedbuys.fromBase64Url
import com.tsubuzaki.circlesgo.sharedbuys.toBase64Url
import com.tsubuzaki.circlesgo.sharedbuys.toHex
import java.security.GeneralSecurityException
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/** Where a shared map lives and the key that opens it. The bytes match `MapLinkAddress` on iOS. */
data class MapLinkAddress(val id: String, val key: String) {

    init {
        require(ID.matches(id) && isValidKey(key)) { "invalid map link" }
    }

    fun seal(file: ByteArray, nonce: ByteArray = SharedBuysCrypto.randomNonce(NONCE_LENGTH)): ByteArray =
        nonce + cipher(Cipher.ENCRYPT_MODE, nonce).doFinal(file)

    fun open(sealed: ByteArray): ByteArray {
        if (sealed.size < NONCE_LENGTH + TAG_LENGTH) throw CustomEventException(Reason.UNREADABLE)
        return try {
            cipher(Cipher.DECRYPT_MODE, sealed.copyOf(NONCE_LENGTH))
                .doFinal(sealed, NONCE_LENGTH, sealed.size - NONCE_LENGTH)
        } catch (e: GeneralSecurityException) {
            throw CustomEventException(Reason.UNREADABLE, e)
        }
    }

    private fun cipher(mode: Int, nonce: ByteArray): Cipher =
        Cipher.getInstance("AES/GCM/NoPadding").apply {
            val sealingKey = SharedBuysCrypto.derive(KEY_INFO, key.fromBase64Url())
            init(mode, SecretKeySpec(sealingKey, "AES"), GCMParameterSpec(TAG_LENGTH * 8, nonce))
            updateAAD(id.toByteArray())
        }

    companion object {
        private const val KEY_INFO = "circles-map/v1/link"
        private const val KEY_LENGTH = 16
        private const val NONCE_LENGTH = 12
        private const val TAG_LENGTH = 16
        private val ID = Regex("[0-9a-f]{32}")
        private val KEY = Regex("[A-Za-z0-9_-]{22}")

        fun isValidID(id: String?): Boolean = id != null && ID.matches(id)

        fun isValidKey(key: String?): Boolean =
            key != null && KEY.matches(key) && runCatching { key.fromBase64Url().size == KEY_LENGTH }.getOrDefault(false)

        fun newID(): String = SharedBuysCrypto.randomNonce(16).toHex()

        fun newKey(): String = SharedBuysCrypto.randomNonce(KEY_LENGTH).toBase64Url()

        /** Reads `https://<relay>/m/<id>#<key>` and `circles-app://map?i=<id>&k=<key>`. */
        fun parse(uri: Uri): MapLinkAddress? {
            val (id, key) = when {
                uri.scheme == "https" && uri.pathSegments.size == 2 && uri.pathSegments[0] == "m" ->
                    uri.pathSegments[1] to uri.fragment
                uri.scheme == "circles-app" && uri.host == "map" ->
                    uri.getQueryParameter("i") to uri.getQueryParameter("k")
                else -> return null
            }
            return if (isValidID(id) && isValidKey(key)) MapLinkAddress(id!!, key!!) else null
        }
    }
}
