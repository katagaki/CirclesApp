package com.tsubuzaki.circlesgo.customevents

import android.content.Intent
import android.net.Uri
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import com.tsubuzaki.circlesgo.customevents.sharing.MapLinkAddress
import com.tsubuzaki.circlesgo.customevents.sharing.SharedMapLink
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.util.Base64

/** `map-link.json` is the same file the iOS and relay tests read. */
@RunWith(RobolectricTestRunner::class)
class MapLinkTest {

    private val fixture = Json.parseToJsonElement(
        javaClass.getResource("/map-link.json")!!.readText()
    ).jsonObject

    private fun text(name: String) = fixture.getValue(name).jsonPrimitive.content
    private fun data(name: String) = Base64.getDecoder().decode(text(name))

    private val address = MapLinkAddress(text("id"), text("key"))

    @Test
    fun readsTheLinksIOSAndTheRelayMake() {
        assertEquals(address, MapLinkAddress.parse(Uri.parse(text("webURL"))))
        assertEquals(address, MapLinkAddress.parse(Uri.parse(text("appURL"))))
        assertEquals(SharedMapImportRequest.MapLink(address), SharedMapLink.request(Uri.parse(text("appURL"))))
    }

    @Test
    fun opensWhatIOSSealed() {
        assertEquals(text("plaintext"), address.open(data("sealedByIOS")).decodeToString())
    }

    @Test
    fun sealsWhatIOSOpens() {
        val expected = data("sealedByAndroid")
        assertArrayEquals(expected, address.seal(text("plaintext").toByteArray(), expected.copyOf(12)))
    }

    @Test
    fun newLinksHaveTheLengthIOSRequires() {
        assertTrue(MapLinkAddress.isValidID(MapLinkAddress.newID()))
        assertEquals(22, MapLinkAddress.newKey().length)
        assertTrue(MapLinkAddress.isValidKey(MapLinkAddress.newKey()))
    }

    @Test
    fun refusesAnotherMapsKeyAndDamagedFiles() {
        val other = MapLinkAddress("0".repeat(32), address.key)
        assertFails(Reason.UNREADABLE) { other.open(data("sealedByIOS")) }
        assertFails(Reason.UNREADABLE) { address.open(ByteArray(5)) }
    }

    @Test
    fun onlyListingLinksTargetTheApp() {
        fun targetsApp(path: String): Boolean {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse("https://circles.ktgk.app$path"))
            return intent.setPackage(context.packageName).resolveActivity(context.packageManager) != null
        }
        for (root in listOf("/gallery", "/g")) {
            assertTrue(targetsApp("$root/${address.id}"))
            assertFalse(targetsApp(root))
            assertFalse(targetsApp("$root/${address.id}.json"))
            assertFalse(targetsApp("$root/${address.id}/1.svg"))
        }
    }

    @Test
    fun ignoresLinksItCannotUse() {
        val id = address.id
        for (url in listOf(
            "https://circles.ktgk.app/m/$id",
            "https://circles.ktgk.app/m/$id#${"A".repeat(43)}",
            "https://example.com/m/$id#${address.key}",
            "https://example.com/g/$id",
            "https://example.com/gallery/$id",
            "https://circles.ktgk.app/gallery",
            "https://circles.ktgk.app/gallery/1234",
            "https://circles.ktgk.app/gallery/$id/preview.svg",
            "https://circles.ktgk.app/g/$id.json",
            "circles-app://map?i=${id.uppercase()}&k=${address.key}",
            "circles-app://gallery?i=1234"
        )) assertNull(url, SharedMapLink.request(Uri.parse(url)))
        assertEquals(
            SharedMapImportRequest.Gallery(id),
            SharedMapLink.request(Uri.parse("circles-app://gallery?i=$id"))
        )
        assertEquals(
            SharedMapImportRequest.Gallery(id),
            SharedMapLink.request(Uri.parse("https://circles.ktgk.app/g/$id"))
        )
        assertEquals(
            SharedMapImportRequest.Gallery(id),
            SharedMapLink.request(Uri.parse("https://circles.ktgk.app/gallery/$id"))
        )
    }
}
