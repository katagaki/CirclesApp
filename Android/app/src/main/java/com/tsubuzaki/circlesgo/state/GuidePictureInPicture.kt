package com.tsubuzaki.circlesgo.state

import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.os.Build
import android.util.Rational
import androidx.activity.ComponentActivity
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import com.tsubuzaki.circlesgo.R

/** Floats the step being walked over other apps while a Guide route is up. */
class GuidePictureInPicture(
    private val activity: ComponentActivity,
    private val navigator: Navigator
) {

    var isShowing by mutableStateOf(activity.isInPictureInPictureMode)
        private set

    private val isSupported = isSupported(activity)

    val isEligible: Boolean
        get() = isSupported && navigator.showsPictureInPicture &&
            navigator.currentStep != null && !navigator.isFinished

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                ACTION_PREVIOUS -> navigator.previous()
                ACTION_NEXT -> navigator.skip()
            }
        }
    }

    fun register() {
        activity.addOnPictureInPictureModeChangedListener { isShowing = it.isInPictureInPictureMode }
        ContextCompat.registerReceiver(
            activity, receiver,
            IntentFilter().apply {
                addAction(ACTION_PREVIOUS)
                addAction(ACTION_NEXT)
            },
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
    }

    fun unregister() {
        activity.unregisterReceiver(receiver)
    }

    fun update() {
        if (isSupported) activity.setPictureInPictureParams(params())
    }

    /** Android 12 and later enter on their own, from the params. */
    fun enterIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && isEligible) {
            activity.enterPictureInPictureMode(params())
        }
    }

    private fun params(): PictureInPictureParams {
        val isOnStep = navigator.currentStep != null && !navigator.isFinished && !navigator.isTrapped
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational(1, 1))
            .setActions(
                listOf(
                    action(
                        ACTION_PREVIOUS, R.drawable.ic_pip_previous, R.string.route_previous,
                        navigator.isFinished || (isOnStep && navigator.stepIndex > 0)
                    ),
                    action(ACTION_NEXT, R.drawable.ic_pip_next, R.string.route_next, isOnStep)
                )
            )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(isEligible).setSeamlessResizeEnabled(false)
        }
        return builder.build()
    }

    private fun action(name: String, icon: Int, title: Int, isEnabled: Boolean): RemoteAction {
        val label = activity.getString(title)
        val intent = PendingIntent.getBroadcast(
            activity, 0, Intent(name).setPackage(activity.packageName), PendingIntent.FLAG_IMMUTABLE
        )
        return RemoteAction(Icon.createWithResource(activity, icon), label, label, intent)
            .apply { this.isEnabled = isEnabled }
    }

    companion object {
        private const val ACTION_PREVIOUS = "com.tsubuzaki.circlesgo.GUIDE_PREVIOUS"
        private const val ACTION_NEXT = "com.tsubuzaki.circlesgo.GUIDE_NEXT"

        fun isSupported(context: Context): Boolean =
            context.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
    }
}
