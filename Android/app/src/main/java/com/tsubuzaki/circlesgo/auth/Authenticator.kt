package com.tsubuzaki.circlesgo.auth

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.Uri
import android.util.Log
import com.tsubuzaki.circlesgo.api.Endpoints
import com.tsubuzaki.circlesgo.api.OnlineState
import com.tsubuzaki.circlesgo.api.auth.OpenIDClient
import com.tsubuzaki.circlesgo.api.auth.OpenIDToken
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

class Authenticator(
    private val context: Context,
    client: OpenIDClient? = null
) {

    companion object {
        private const val TAG = "Authenticator"
        private const val PREFS_NAME = "circles_prefs"
        private const val USING_WITHOUT_ACCOUNT_KEY = "Auth.UsingWithoutAccount"
        private val json by lazy { Json { ignoreUnknownKeys = true } }

        fun loadClient(context: Context): OpenIDClient {
            val inputStream = context.assets.open("OpenID.json")
            val jsonString = inputStream.bufferedReader().readText()
            return json.decodeFromString(OpenIDClient.serializer(), jsonString)
        }
    }

    private val client: OpenIDClient by lazy { client ?: loadClient(context) }

    private val prefs by lazy {
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    private val tokenStore = TokenStore(context)

    private val _isUsingWithoutAccount = MutableStateFlow(
        prefs.getBoolean(USING_WITHOUT_ACCOUNT_KEY, false)
    )
    val isUsingWithoutAccount: StateFlow<Boolean> = _isUsingWithoutAccount

    fun enterWithoutAccount() {
        prefs.edit().putBoolean(USING_WITHOUT_ACCOUNT_KEY, true).apply()
        _isUsingWithoutAccount.value = true
        _isAuthenticating.value = false
    }

    fun exitWithoutAccount() {
        prefs.edit().putBoolean(USING_WITHOUT_ACCOUNT_KEY, false).apply()
        _isUsingWithoutAccount.value = false
        if (_token.value == null) {
            _isAuthenticating.value = true
        }
    }

    private val _isAuthenticating = MutableStateFlow(false)
    val isAuthenticating: StateFlow<Boolean> = _isAuthenticating

    private val _isReady = MutableStateFlow(false)
    val isReady: StateFlow<Boolean> = _isReady

    private val _onlineState = MutableStateFlow(OnlineState.UNDETERMINED)
    val onlineState: StateFlow<OnlineState> = _onlineState

    private val _token = MutableStateFlow<OpenIDToken?>(null)
    val token: StateFlow<OpenIDToken?> = _token

    private var code: String? = null
    @Volatile
    private var isRefreshing = false

    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    @Volatile
    private var isTornDown: Boolean = false

    val authURL: String
        get() {
            val baseURL = "${Endpoints.circleMsAuthEndpoint}/OAuth2"
            val params = mapOf(
                "response_type" to "code",
                "client_id" to client.id,
                "redirect_uri" to client.redirectURL,
                "state" to "auth",
                "scope" to "circle_read circle_write favorite_read favorite_write user_info"
            )
            val queryString = params.entries.joinToString("&") { (key, value) ->
                "$key=${URLEncoder.encode(value, "UTF-8")}"
            }
            return "$baseURL?$queryString"
        }

    // MARK: Reachability

    fun setupReachability(scope: CoroutineScope) {
        scope.launch(Dispatchers.IO) {
            val connectivityManager =
                context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager

            val activeNetwork = connectivityManager.activeNetwork
            val capabilities = connectivityManager.getNetworkCapabilities(activeNetwork)
            if (capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true) {
                handleReachable(scope)
            } else {
                handleUnreachable()
            }

            val callback = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) {
                    handleReachable(scope)
                }

                override fun onLost(network: Network) {
                    handleUnreachable()
                }
            }

            synchronized(this@Authenticator) {
                if (isTornDown) return@launch
                networkCallback = callback
                connectivityManager.registerDefaultNetworkCallback(callback)
            }
        }
    }

    @Synchronized
    fun teardownReachability() {
        isTornDown = true
        networkCallback?.let {
            val connectivityManager =
                context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            connectivityManager.unregisterNetworkCallback(it)
            networkCallback = null
        }
    }

    @Synchronized
    private fun handleReachable(scope: CoroutineScope) {
        _onlineState.value = OnlineState.ONLINE
        if (_isAuthenticating.value || isRefreshing) return
        val hasValidToken = !_token.value?.accessToken.isNullOrEmpty() &&
            tokenStore.getTokenExpiryDate() > System.currentTimeMillis()
        if (hasValidToken || restoreAuthenticationFromStore()) {
            _isReady.value = true
            return
        }
        val stored = tokenStore.getToken()
        if (stored == null || stored.refreshToken.isEmpty()) {
            resetAuthentication()
            _isReady.value = true
            return
        }
        isRefreshing = true
        scope.launch {
            _token.value = stored
            refreshAuthenticationToken()
            isRefreshing = false
            _isReady.value = true
        }
    }

    @Synchronized
    private fun handleUnreachable() {
        _onlineState.value = OnlineState.OFFLINE
        if (!_isReady.value) {
            if (!restoreAuthenticationFromStore()) {
                val stored = if (tokenStore.hasStoredToken()) tokenStore.getToken() else null
                if (stored != null && stored.accessToken.isNotEmpty()) {
                    _token.value = stored
                } else {
                    useOfflineAuthenticationToken()
                }
            }
            _isReady.value = true
        } else {
            useOfflineAuthenticationToken()
        }
    }

    // MARK: Authentication

    private fun restoreAuthenticationFromStore(): Boolean {
        if (!tokenStore.hasStoredToken()) return false
        val expiryDate = tokenStore.getTokenExpiryDate()
        if (expiryDate > System.currentTimeMillis()) {
            val savedToken = tokenStore.getToken()
            if (savedToken != null) {
                _token.value = savedToken
                return true
            }
        }
        return false
    }

    fun resetAuthentication() {
        code = null
        _token.value = null
        if (tokenStore.hasStoredToken()) {
            tokenStore.clearAll()
        }
        _isAuthenticating.value = true
    }

    fun getAuthenticationCode(uri: Uri): Boolean {
        val codeParam = uri.getQueryParameter("code")
        val stateParam = uri.getQueryParameter("state")

        if (codeParam != null && stateParam == "auth") {
            this.code = codeParam
            return true
        }
        return false
    }

    suspend fun getAuthenticationToken() {
        val params = mutableMapOf(
            "grant_type" to "authorization_code",
            "code" to (code ?: ""),
            "client_id" to client.id,
            "client_secret" to client.secret
        )

        val result = performTokenRequest(params)
        if (result == TokenRequestResult.SUCCESS) {
            _isAuthenticating.value = false
        } else {
            _token.value = null
            _isAuthenticating.value = true
        }
    }

    private fun useOfflineAuthenticationToken() {
        if (_token.value == null) {
            _token.value = OpenIDToken()
        }
    }

    /** Only a refused refresh token signs the user out; a failed connection keeps the old token. */
    private suspend fun refreshAuthenticationToken() {
        val refreshToken = _token.value?.refreshToken ?: return
        val params = mutableMapOf(
            "grant_type" to "refresh_token",
            "refresh_token" to refreshToken,
            "client_id" to client.id,
            "client_secret" to client.secret
        )
        if (performTokenRequest(params) == TokenRequestResult.REJECTED) resetAuthentication()
    }

    private enum class TokenRequestResult { SUCCESS, REJECTED, FAILED }

    private suspend fun performTokenRequest(parameters: Map<String, String>): TokenRequestResult =
        withContext(Dispatchers.IO) {
            try {
                val url = URL("${Endpoints.circleMsAuthEndpoint}/OAuth2/Token")
                val connection = url.openConnection() as HttpURLConnection
                connection.requestMethod = "POST"
                connection.setRequestProperty("Content-Type", "application/x-www-form-urlencoded")
                connection.connectTimeout = 2000
                connection.readTimeout = 5000
                connection.doOutput = true

                val body = parameters.entries.joinToString("&") { (key, value) ->
                    "$key=${URLEncoder.encode(value, "UTF-8")}"
                }
                connection.outputStream.use { it.write(body.toByteArray()) }

                val responseCode = connection.responseCode
                if (responseCode == HttpURLConnection.HTTP_OK) {
                    val responseBody =
                        BufferedReader(InputStreamReader(connection.inputStream)).readText()
                    if (decodeAuthenticationToken(responseBody)) {
                        TokenRequestResult.SUCCESS
                    } else {
                        TokenRequestResult.REJECTED
                    }
                } else {
                    Log.e(TAG, "Token request failed: HTTP $responseCode")
                    when (responseCode) {
                        HttpURLConnection.HTTP_BAD_REQUEST, HttpURLConnection.HTTP_UNAUTHORIZED ->
                            TokenRequestResult.REJECTED
                        else -> TokenRequestResult.FAILED
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Token request failed", e)
                TokenRequestResult.FAILED
            }
        }

    private fun decodeAuthenticationToken(responseBody: String): Boolean {
        return try {
            val token = json.decodeFromString(OpenIDToken.serializer(), responseBody)
            _token.value = token
            prefs.edit().putBoolean(USING_WITHOUT_ACCOUNT_KEY, false).apply()
            _isUsingWithoutAccount.value = false
            updateTokenExpiryDate(token)
            tokenStore.saveToken(token)
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to decode token", e)
            code = null
            _token.value = null
            _isAuthenticating.value = true
            false
        }
    }

    private fun updateTokenExpiryDate(token: OpenIDToken) {
        val expiresIn = maxOf(0, (token.expiresIn.toIntOrNull() ?: 0) - 3600)
        val expiryMillis = System.currentTimeMillis() + (expiresIn * 1000L)
        tokenStore.saveTokenExpiryDate(expiryMillis)
    }
}
