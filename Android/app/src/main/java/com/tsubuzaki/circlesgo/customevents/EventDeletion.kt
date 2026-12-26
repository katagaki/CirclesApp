package com.tsubuzaki.circlesgo.customevents

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.tsubuzaki.circlesgo.customevents.sharing.MapRelayClient

/** Deletes an event once its shared copies are offline, or once the user accepts leaving them there. */
class EventDeletion(
    private val eventID: String,
    private val customEvents: CustomEventStore,
    private val relay: MapRelayClient
) {
    enum class Step { CONFIRM, WORKING, WITHDRAW_FAILED, DELETE_FAILED, DONE }

    var step by mutableStateOf(Step.CONFIRM)
        private set

    suspend fun delete(leavesSharedCopies: Boolean = false) {
        if (step == Step.WORKING) return
        step = Step.WORKING
        step = when {
            !leavesSharedCopies && !succeeds { customEvents.withdraw(eventID, relay) } -> Step.WITHDRAW_FAILED
            !succeeds { customEvents.deleteEvent(eventID) } -> Step.DELETE_FAILED
            else -> Step.DONE
        }
    }

    private suspend fun succeeds(action: suspend () -> Unit): Boolean = try {
        action()
        true
    } catch (_: CustomEventException) {
        false
    }
}
