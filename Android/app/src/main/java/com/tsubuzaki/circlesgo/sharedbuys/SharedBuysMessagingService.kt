package com.tsubuzaki.circlesgo.sharedbuys

import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/** The push carries no content, so the notification is composed here from the log. */
class SharedBuysMessagingService : FirebaseMessagingService() {

    override fun onCreate() {
        SharedBuysPush.ensureInitialized(this)
        super.onCreate()
    }

    override fun onNewToken(token: String) {
        SharedBuysPush.store(this, token)
        val session = SharedBuysHost.sessionOrNull() ?: return
        if (session.isActive) session.connect()
    }

    override fun onMessageReceived(message: RemoteMessage) {
        if (message.data["t"] != "sync") return
        val session = SharedBuysHost.session(applicationContext)
        if (!session.isActive) return
        SharedBuysLiveUpdateService.update(applicationContext, session)
        session.resume()
    }
}
