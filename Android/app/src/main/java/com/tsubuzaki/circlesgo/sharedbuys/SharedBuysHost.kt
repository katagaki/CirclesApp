package com.tsubuzaki.circlesgo.sharedbuys

import android.content.Context
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob

/** One session per process, because a second would overwrite the first's snapshot. */
object SharedBuysHost {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var session: SharedBuysSession? = null

    @Synchronized
    fun session(context: Context): SharedBuysSession {
        val existing = session
        if (existing != null) return existing
        val created = SharedBuysSession(context.applicationContext, scope)
        session = created
        created.restore()
        return created
    }

    @Synchronized
    fun sessionAsync(context: Context): SharedBuysSession {
        val existing = session
        if (existing != null) return existing
        val created = SharedBuysSession(context.applicationContext, scope)
        session = created
        created.restoreAsync()
        return created
    }

    @Synchronized
    fun sessionOrNull(): SharedBuysSession? = session
}
