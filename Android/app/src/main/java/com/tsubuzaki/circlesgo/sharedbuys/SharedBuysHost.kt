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
        val created = create(context.applicationContext)
        created.restore()
        return created
    }

    @Synchronized
    fun sessionAsync(context: Context): SharedBuysSession {
        val existing = session
        if (existing != null) return existing
        val created = create(context.applicationContext)
        created.restoreAsync()
        return created
    }

    private fun create(context: Context): SharedBuysSession {
        val created = SharedBuysSession(context, scope)
        created.onChanged = { SharedBuysLiveUpdateService.update(context, created) }
        session = created
        return created
    }

    @Synchronized
    fun sessionOrNull(): SharedBuysSession? = session
}
