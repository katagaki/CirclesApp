package com.tsubuzaki.circlesgo.ui.customevents

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import com.tsubuzaki.circlesgo.auth.Authenticator
import com.tsubuzaki.circlesgo.customevents.CustomEventStore
import com.tsubuzaki.circlesgo.state.Unifier

/** Shows the requested shared map over any screen, starting over when another one is opened. */
@Composable
fun SharedMapImportHost(
    unifier: Unifier,
    customEvents: CustomEventStore,
    authenticator: Authenticator,
    onClosed: () -> Unit,
    onImported: () -> Unit
) {
    val pending by unifier.sharedMapImportRequest.collectAsState()
    val token by authenticator.token.collectAsState()
    val isUsingWithoutAccount by authenticator.isUsingWithoutAccount.collectAsState()
    val request = pending ?: return

    fun close() {
        unifier.clearSharedMapImport(request)
        onClosed()
    }

    key(request) {
        SharedMapImportSheet(
            request = request,
            customEvents = customEvents,
            isSignedIn = token != null && !isUsingWithoutAccount,
            onImported = {
                close()
                onImported()
            },
            onDismiss = ::close
        )
    }
}
