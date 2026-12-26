package com.tsubuzaki.circlesgo.api.catalog

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class WebCatalogDatabase(
    val status: String,
    val response: Response
) {
    @Serializable
    data class Response(
        @SerialName("url") val urls: Map<String, String>,
        @SerialName("md5") val hashes: Map<String, String>,
        @SerialName("updatedate") val updateDate: String
    ) {
        fun databaseForText(): String? = urls["textdb_sqlite3_zip_url_ssl"]

        fun databaseFor211By300Images(): String? = urls["imagedb1_zip_url_ssl"]

        fun databaseForCorporateBooths(): String? = urls["boothdb_zip_url_ssl"]
    }
}
