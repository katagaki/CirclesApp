package com.tsubuzaki.circlesgo.customevents.sharing

import android.net.Uri
import com.tsubuzaki.circlesgo.BuildConfig
import com.tsubuzaki.circlesgo.customevents.SharedMapImportRequest

object SharedMapLink {

    /** Reads a link to a shared map or a gallery listing, from the web or the relay's Open button. */
    fun request(uri: Uri): SharedMapImportRequest? {
        if (uri.scheme == "https" && uri.host != BuildConfig.RELAY_HOST) return null
        MapLinkAddress.parse(uri)?.let { return SharedMapImportRequest.MapLink(it) }
        val id = when {
            uri.scheme == "https" && uri.pathSegments.size == 2 && uri.pathSegments[0] == "g" -> uri.pathSegments[1]
            uri.scheme == "circles-app" && uri.host == "gallery" -> uri.getQueryParameter("i")
            else -> null
        }
        return if (id != null && MapLinkAddress.isValidID(id)) SharedMapImportRequest.Gallery(id) else null
    }
}
