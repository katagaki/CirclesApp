package com.tsubuzaki.circlesgo.customevents

import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.sharing.ByteBudget
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapPackage
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapWriter
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

@RunWith(RobolectricTestRunner::class)
class SharedMapPackageTest {

    private val store = CustomEventStore(context)

    private fun entries(): MutableMap<String, ByteArray> = runBlocking {
        val event = store.importEvent("Fes")
        store.addCircle(event, "Circle", cut = image())
        val file = SharedMapWriter(store.event(event.id), store.mapImagesDir, store.cutImagesDir).write(true)
        val zip = ZipInputStream(file.inputStream())
        generateSequence { zip.nextEntry }.associate { it.name to zip.readBytes() }.toMutableMap()
    }

    private fun zip(entries: Map<String, ByteArray>): ByteArray {
        val output = ByteArrayOutputStream()
        ZipOutputStream(output).use { zip ->
            for ((name, data) in entries) {
                zip.putNextEntry(ZipEntry(name))
                zip.write(data)
            }
        }
        return output.toByteArray()
    }

    private fun assertUnreadable(entries: Map<String, ByteArray>, reason: Reason = Reason.UNREADABLE) {
        val directory = workingDirectory()
        assertFails(reason) { SharedMapPackage.read(zip(entries).inputStream(), directory) }
        assertFalse(directory.exists())
    }

    private fun MutableMap<String, ByteArray>.editManifest(edit: (String) -> String) =
        apply { put("manifest.json", edit(getValue("manifest.json").decodeToString()).toByteArray()) }

    @Test
    fun unpacksOnlyWhatTheManifestNames() = runBlocking {
        val directory = workingDirectory()
        val files = entries().apply { put("unrelated.bin", ByteArray(5_000_000)) }
        val shared = SharedMapPackage.read(zip(files).inputStream(), directory)
        assertEquals(1, shared.cutImages.size)
        assertEquals(
            setOf("package.zip", "manifest.json", "map-1", "cut-1"),
            directory.list()!!.toSet()
        )
        assertTrue(directory.walk().filter { it.isFile }.all { it.length() < 1_000_000 })
        shared.discard()
        assertFalse(directory.exists())
    }

    @Test
    fun refusesFilesThatExpandTooFar() {
        assertUnreadable(entries().apply { put("maps/1.webp", ByteArray(40_000_001)) })
        val file = File.createTempFile("budget", null, context.cacheDir)
        val budget = ByteBudget(100)
        budget.copy(ByteArray(60).inputStream(), file, 60)
        assertFails(Reason.UNREADABLE) { budget.copy(ByteArray(60).inputStream(), file, 60) }
    }

    @Test
    fun refusesMissingOrMismatchedMapImages() {
        assertUnreadable(entries().apply { remove("maps/1.webp") })
        assertUnreadable(entries().apply { put("maps/1.webp", byteArrayOf(1, 2, 3)) })
        assertUnreadable(entries().editManifest { it.replace("\"width\":256", "\"width\":300") })
        assertUnreadable(mapOf("manifest.json" to "{}".toByteArray()))
        assertFails(Reason.UNREADABLE) {
            SharedMapPackage.read("not a zip".byteInputStream(), workingDirectory())
        }
    }

    @Test
    fun reportsNewerVersions() =
        assertUnreadable(entries().editManifest { it.replace("\"version\":1", "\"version\":2") }, Reason.NEWER_VERSION)

    @Test
    fun importsWithoutACutThatCannotBeRead() = runBlocking {
        val files = entries().apply { put("cuts/1.jpg", byteArrayOf(1, 2, 3)) }
        val shared = SharedMapPackage.read(zip(files).inputStream(), workingDirectory())
        assertEquals(1, shared.circles.size)
        assertTrue(shared.cutImages.isEmpty())
    }
}
