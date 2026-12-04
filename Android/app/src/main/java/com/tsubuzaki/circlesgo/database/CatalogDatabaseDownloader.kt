package com.tsubuzaki.circlesgo.database

import android.util.Log
import com.tsubuzaki.circlesgo.api.Endpoints
import com.tsubuzaki.circlesgo.api.auth.OpenIDToken
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogDatabase
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogEvent
import com.tsubuzaki.circlesgo.network.Downloader
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.zip.ZipFile

class CatalogDatabaseDownloader(
    private val catalogDatabase: CatalogDatabase
) {
    companion object {
        private const val TAG = "CatalogDatabaseDownloader"
        private val json = Json { ignoreUnknownKeys = true }
    }

    suspend fun downloadTextDatabase(
        event: WebCatalogEvent.Response.Event,
        authToken: OpenIDToken,
        updateProgress: suspend (Double?) -> Unit
    ) {
        val file = download(event, DatabaseType.TEXT, authToken, updateProgress = updateProgress)
        if (file != null) {
            catalogDatabase.setTextDatabaseFile(file)
        }
    }

    suspend fun downloadImageDatabase(
        event: WebCatalogEvent.Response.Event,
        authToken: OpenIDToken,
        updateProgress: suspend (Double?) -> Unit
    ) {
        val file = download(event, DatabaseType.IMAGES, authToken, updateProgress = updateProgress)
        if (file != null) {
            catalogDatabase.setImageDatabaseFile(file)
        }
    }

    /**
     * Downloads the text and image databases for any event without
     * repointing the active database connections. Used for downloading
     * event data in the background while another event stays active.
     */
    suspend fun downloadEventData(
        event: WebCatalogEvent.Response.Event,
        databaseInformation: WebCatalogDatabase,
        authToken: OpenIDToken,
        updateProgress: suspend (Double?) -> Unit
    ): Boolean {
        val textFile = download(event, DatabaseType.TEXT, authToken, databaseInformation) { progress ->
            updateProgress(progress?.times(0.1))
        }
        updateProgress(0.1)
        val imageFile = download(event, DatabaseType.IMAGES, authToken, databaseInformation) { progress ->
            updateProgress(progress?.let { 0.1 + it * 0.9 })
        }
        return textFile != null && imageFile != null
    }

    suspend fun refreshCorporateDatabase(
        event: WebCatalogEvent.Response.Event,
        authToken: OpenIDToken,
        informationOverride: WebCatalogDatabase? = null,
        isActiveEvent: Boolean = true,
        updateProgress: suspend (Double?) -> Unit = {}
    ): Boolean = withContext(Dispatchers.IO) {
        val corporate = catalogDatabase.corporate
        val information = informationOverride
            ?: fetchCorporateDatabaseInformation(event, authToken)
            ?: return@withContext false
        val downloadURL = information.response.databaseForCorporateBooths() ?: return@withContext false
        val destination = corporate.file(event.number)
        if (destination.exists() && corporate.updateDate(event.number) == information.response.updateDate) {
            return@withContext false
        }
        val dataStoreDir = catalogDatabase.dataStoreDir
        val zipped = try {
            Downloader().download(downloadURL, dataStoreDir) { progress ->
                updateProgress(progress)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Corporate database download failed", e)
            return@withContext false
        }
        updateProgress(null)
        if (isActiveEvent) corporate.disconnect()
        val unzipped = unzip(zipped, dataStoreDir) {} ?: return@withContext false
        if (unzipped.name != destination.name) {
            destination.delete()
            if (!unzipped.renameTo(destination)) return@withContext false
        }
        corporate.setUpdateDate(event.number, information.response.updateDate)
        if (isActiveEvent) corporate.attach(destination)
        true
    }

    suspend fun fetchCorporateDatabaseInformation(
        event: WebCatalogEvent.Response.Event,
        authToken: OpenIDToken
    ): WebCatalogDatabase? = withContext(Dispatchers.IO) {
        try {
            val url = URL(
                "${Endpoints.circleMsAPIEndpoint}/CatalogBase/Booth/?event_id=${event.id}&event_no=${event.number}"
            )
            val connection = url.openConnection() as HttpURLConnection
            connection.requestMethod = "GET"
            connection.setRequestProperty("Authorization", "Bearer ${authToken.accessToken}")
            try {
                if (connection.responseCode != HttpURLConnection.HTTP_OK) return@withContext null
                val body = connection.inputStream.bufferedReader().readText()
                json.decodeFromString<WebCatalogDatabase>(body)
                    .takeIf { it.response.databaseForCorporateBooths() != null }
            } finally {
                connection.disconnect()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to fetch corporate database information", e)
            null
        }
    }

    suspend fun estimateDownloadSize(
        databaseInformation: WebCatalogDatabase
    ): Long? = withContext(Dispatchers.IO) {
        val urls = listOfNotNull(
            databaseInformation.response.databaseForText(),
            databaseInformation.response.databaseFor211By300Images()
        )
        if (urls.isEmpty()) return@withContext null

        var total = 0L
        for (urlString in urls) {
            val connection = try {
                (URL(urlString).openConnection() as HttpURLConnection).apply {
                    requestMethod = "HEAD"
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to estimate download size", e)
                return@withContext null
            }
            try {
                if (connection.responseCode != HttpURLConnection.HTTP_OK) {
                    return@withContext null
                }
                val length = connection.contentLengthLong
                if (length <= 0) return@withContext null
                total += length
            } catch (e: Exception) {
                Log.e(TAG, "Failed to estimate download size", e)
                return@withContext null
            } finally {
                connection.disconnect()
            }
        }
        total
    }

    private suspend fun download(
        event: WebCatalogEvent.Response.Event,
        type: DatabaseType,
        authToken: OpenIDToken,
        databaseInformationOverride: WebCatalogDatabase? = null,
        updateProgress: suspend (Double?) -> Unit
    ): File? = withContext(Dispatchers.IO) {
        val dataStoreDir = catalogDatabase.dataStoreDir
        val databaseFileName = catalogDatabase.getDatabaseFileName(event, type)
        val databaseFile = File(dataStoreDir, databaseFileName)

        if (databaseFile.exists()) {
            return@withContext databaseFile
        }

        if (!dataStoreDir.exists()) {
            dataStoreDir.mkdirs()
        }

        val databaseInfo = databaseInformationOverride ?: run {
            if (catalogDatabase.databaseInformation == null) {
                val info = fetchDatabaseInformation(event, authToken)
                if (info != null) {
                    catalogDatabase.setDatabaseInformation(info)
                }
            }
            catalogDatabase.databaseInformation
        } ?: return@withContext null

        val downloadURL = when (type) {
            DatabaseType.TEXT -> databaseInfo.response.databaseForText()
            DatabaseType.IMAGES -> databaseInfo.response.databaseFor211By300Images()
        } ?: return@withContext null

        val downloader = Downloader()
        val zippedFile = try {
            downloader.download(downloadURL, dataStoreDir) { progress ->
                updateProgress(progress)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Download failed", e)
            return@withContext null
        }

        updateProgress(null)

        unzip(zippedFile, dataStoreDir, updateProgress)
    }

    suspend fun fetchDatabaseInformation(
        event: WebCatalogEvent.Response.Event,
        authToken: OpenIDToken
    ): WebCatalogDatabase? = withContext(Dispatchers.IO) {
        try {
            val url = URL("${Endpoints.circleMsAPIEndpoint}/CatalogBase/All/")
            val connection = url.openConnection() as HttpURLConnection
            connection.requestMethod = "POST"
            connection.setRequestProperty("Authorization", "Bearer ${authToken.accessToken}")
            connection.doOutput = true

            val body = "event_id=${event.id}&event_no=${event.number}"
            connection.outputStream.use { it.write(body.toByteArray()) }

            val responseCode = connection.responseCode
            if (responseCode == HttpURLConnection.HTTP_OK) {
                val responseBody = connection.inputStream.bufferedReader().readText()
                json.decodeFromString<WebCatalogDatabase>(responseBody)
            } else {
                Log.e(TAG, "Failed to fetch database info: HTTP $responseCode")
                null
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to fetch database information", e)
            null
        }
    }

    private suspend fun unzip(
        zipFile: File,
        destinationDir: File,
        updateProgress: suspend (Double?) -> Unit
    ): File? {
        return try {
            var extractedFile: File? = null
            withContext(Dispatchers.IO) {
                ZipFile(zipFile)
            }.use { zip ->
                val entries = zip.entries().asSequence().toList()
                val totalSize = entries.filter { !it.isDirectory }.sumOf { it.size }.toDouble()
                var extractedSize = 0.0

                for (entry in entries) {
                    val outFile = File(destinationDir, entry.name)
                    // Guard against zip slip
                    if (!outFile.canonicalPath.startsWith(destinationDir.canonicalPath)) {
                        throw SecurityException($$"Zip entry outside target directory: ${entry.name}")
                    }

                    if (entry.isDirectory) {
                        outFile.mkdirs()
                    } else {
                        if (extractedFile == null) {
                            extractedFile = outFile
                        }
                        outFile.parentFile?.mkdirs()
                        zip.getInputStream(entry).use { input ->
                            FileOutputStream(outFile).use { output ->
                                val buffer = ByteArray(8192)
                                var len: Int
                                while (input.read(buffer).also { len = it } != -1) {
                                    output.write(buffer, 0, len)
                                    extractedSize += len
                                    if (totalSize > 0) {
                                        updateProgress(extractedSize / totalSize)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            if (!zipFile.delete() && zipFile.exists()) {
                Log.w(TAG, "Failed to delete zip file: ${zipFile.name}")
            }
            extractedFile
        } catch (e: Exception) {
            Log.e(TAG, "Failed to unzip", e)
            null
        }
    }
}
