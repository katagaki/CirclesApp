package com.tsubuzaki.circlesgo.customevents

import androidx.annotation.StringRes
import com.tsubuzaki.circlesgo.R

/** A failure the user can act on, with the message to show for it. */
class CustomEventException(
    val reason: Reason,
    cause: Throwable? = null
) : Exception(reason.name, cause) {

    enum class Reason(@param:StringRes val message: Int) {
        UNREADABLE(R.string.custom_events_error_unreadable),
        NEWER_VERSION(R.string.custom_events_error_newer_version),
        COULD_NOT_WRITE(R.string.custom_events_error_could_not_write),
        COULD_NOT_SAVE(R.string.custom_events_error_could_not_save),
        INCOMPLETE(R.string.custom_events_error_incomplete),
        CHANGED(R.string.custom_events_error_changed),
        LINK_NOT_FOUND(R.string.custom_events_error_link_not_found),
        LINK_TOO_LARGE(R.string.custom_events_error_link_too_large),
        LINK_UNSUPPORTED(R.string.custom_events_error_link_unsupported),
        LINK_UNAVAILABLE(R.string.custom_events_error_link_unavailable)
    }

    companion object {
        @StringRes
        fun message(error: Throwable, fallback: Reason): Int =
            ((error as? CustomEventException)?.reason ?: fallback).message
    }
}
