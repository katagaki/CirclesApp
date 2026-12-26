package com.tsubuzaki.circlesgo.customevents.sharing

import com.tsubuzaki.circlesgo.customevents.CustomEvent

/** What updating an event with a shared map would do to it. */
enum class SharedMapStatus {
    UPDATE,
    UP_TO_DATE,
    REPLACES_EDITS,
    OLDER;

    companion object {
        fun of(shared: SharedMapPackage, existing: CustomEvent): SharedMapStatus {
            val localRevision = existing.revision ?: 1
            return when {
                existing.maps.map { it.copy(filename = "") } == shared.maps -> UP_TO_DATE
                localRevision != existing.importedRevision -> REPLACES_EDITS
                shared.revision < localRevision -> OLDER
                else -> UPDATE
            }
        }
    }
}
