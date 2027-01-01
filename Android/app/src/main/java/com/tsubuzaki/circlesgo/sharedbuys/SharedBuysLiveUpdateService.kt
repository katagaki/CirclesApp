package com.tsubuzaki.circlesgo.sharedbuys

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.tsubuzaki.circlesgo.MainActivity
import com.tsubuzaki.circlesgo.R

/** A foreground service so a push can sync after the app is swiped away. */
class SharedBuysLiveUpdateService : Service() {

    private var session: SharedBuysSession? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val current = session ?: SharedBuysHost.session(this).also { session = it }
        val isForeground = isNeeded(this, current) && runCatching {
            startForeground(NOTIFICATION_ID, notification(this, current))
        }.isSuccess
        if (!isForeground) {
            stopSelf()
            return START_NOT_STICKY
        }
        running = this
        return START_STICKY
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        stopSelf()
    }

    override fun onDestroy() {
        super.onDestroy()
        if (running === this) running = null
        session = null
    }

    companion object {

        const val NOTIFICATION_ID = 4801

        private const val TAG = "SharedBuysLiveUpdate"

        @Volatile
        private var running: SharedBuysLiveUpdateService? = null

        /** Shows the notification exactly while this member still has something to buy. */
        fun update(context: Context, session: SharedBuysSession) {
            val intent = Intent(context, SharedBuysLiveUpdateService::class.java)
            if (!isNeeded(context, session)) {
                context.stopService(intent)
                return
            }
            if (running != null) {
                NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification(context, session))
                return
            }
            // startForegroundService() would crash the app if the service then failed to go foreground.
            runCatching { context.startService(intent) }
                .onFailure { Log.w(TAG, "Could not start the live update", it) }
        }

        private fun isNeeded(context: Context, session: SharedBuysSession): Boolean =
            session.isActive &&
                assigned(session).any { it.status == SharedBuyStatus.PENDING } &&
                canNotify(context)

        private fun canNotify(context: Context): Boolean {
            val manager = NotificationManagerCompat.from(context)
            if (!manager.areNotificationsEnabled()) return false
            val channel = manager.getNotificationChannel(context.getString(R.string.shared_buys_channel_id))
            return channel?.importance != NotificationManager.IMPORTANCE_NONE
        }

        private fun assigned(session: SharedBuysSession): List<SharedBuyItem> = session.items.filter {
            it.assignee == session.actorPid && !it.isRemoved && it.status != SharedBuyStatus.CANCELLED
        }

        private fun channel(context: Context) {
            val channel = NotificationChannel(
                context.getString(R.string.shared_buys_channel_id),
                context.getString(R.string.shared_buys_channel_name),
                NotificationManager.IMPORTANCE_LOW
            )
            channel.setShowBadge(false)
            NotificationManagerCompat.from(context).createNotificationChannel(channel)
        }

        private fun notification(context: Context, session: SharedBuysSession): Notification {
            channel(context)
            val mine = assigned(session)
            val bought = mine.count { it.status == SharedBuyStatus.BOUGHT }
            val next = mine.firstOrNull { it.status == SharedBuyStatus.PENDING }
            val title = next?.name ?: context.getString(R.string.shared_buys_live_done)
            val text = if (next != null) {
                context.getString(R.string.shared_buys_live_next, next.cost, bought, mine.size)
            } else {
                context.getString(R.string.shared_buys_live_progress, bought, mine.size)
            }
            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_IMMUTABLE
            )
            val builder = NotificationCompat.Builder(context, context.getString(R.string.shared_buys_channel_id))
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(text)
                .setContentIntent(open)
                .setOngoing(true)
                .setSilent(true)
                .setCategory(NotificationCompat.CATEGORY_PROGRESS)
                .setPriority(NotificationCompat.PRIORITY_LOW)
            if (Build.VERSION.SDK_INT >= 36 && mine.isNotEmpty()) {
                builder.setStyle(
                    NotificationCompat.ProgressStyle()
                        .setProgress(bought)
                        .setProgressSegments(
                            mine.map { NotificationCompat.ProgressStyle.Segment(1) }
                        )
                )
            } else if (mine.isNotEmpty()) {
                builder.setProgress(mine.size, bought, false)
            }
            return builder.build()
        }
    }
}
