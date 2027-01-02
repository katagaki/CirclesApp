package com.tsubuzaki.circlesgo.sharedbuys

import com.tsubuzaki.circlesgo.BuildConfig

object SharedBuysRelays {

    /** 10.0.2.2 is the emulator's alias for the host. */
    private const val DEVELOPMENT_BASE_URL = "ws://10.0.2.2:8787"

    val baseUrl: String = if (BuildConfig.DEBUG) DEVELOPMENT_BASE_URL else "wss://${BuildConfig.RELAY_HOST}"
}
