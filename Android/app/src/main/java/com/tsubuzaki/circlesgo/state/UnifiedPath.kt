package com.tsubuzaki.circlesgo.state

enum class UnifiedPath(val identifier: String) {
    MAP("Map"),
    CIRCLES("Circles"),
    FAVORITES("Favorites"),
    BUYS("Buys"),
    NAVI("Navi"),
    CIRCLE_DETAIL("CircleDetail"),
    CORPORATE_DETAIL("CorporateDetail"),
    MY("My"),
    MORE("More"),
    MORE_DB_ADMIN("More.DBAdmin"),
    MORE_ATTRIBUTIONS("More.Attributions");

    companion object {
        fun fromIdentifier(id: String): UnifiedPath? {
            return entries.find { it.identifier == id }
        }
    }
}

enum class SidebarPosition {
    LEADING,
    TRAILING
}
