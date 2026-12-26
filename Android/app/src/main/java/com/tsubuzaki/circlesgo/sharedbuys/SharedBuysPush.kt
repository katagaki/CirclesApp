package com.tsubuzaki.circlesgo.sharedbuys

import android.content.Context
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging

/** Cached so a hello can carry the token without waiting on Firebase. */
object SharedBuysPush {

    private const val PREFERENCES = "SharedBuys"
    private const val TOKEN_KEY = "PushToken"

    fun token(context: Context): String? =
        context.applicationContext
            .getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .getString(TOKEN_KEY, null)

    fun store(context: Context, token: String) {
        context.applicationContext
            .getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .putString(TOKEN_KEY, token)
            .apply()
    }

    fun ensureInitialized(context: Context) {
        val appContext = context.applicationContext
        if (FirebaseApp.getApps(appContext).isEmpty()) {
            FirebaseApp.initializeApp(appContext)
        }
    }

    /** Fetches the token if it is not cached yet, reconnecting once so the relay learns it. */
    fun refresh(context: Context, onFresh: (String) -> Unit) {
        ensureInitialized(context)
        val known = token(context)
        FirebaseMessaging.getInstance().token.addOnSuccessListener { token ->
            if (token.isNullOrEmpty() || token == known) return@addOnSuccessListener
            store(context, token)
            onFresh(token)
        }
    }
}
