import Foundation
import Testing
@testable import ORBiT

/// `map-link.json` is the same file the Android and relay tests read.
struct MapLinkTests {

    struct Fixture: Decodable {
        let id: String
        let key: String
        let webURL: URL
        let appURL: URL
        let plaintext: String
        let sealedByIOS: Data
        let sealedByAndroid: Data
    }

    final class BundleMarker { }

    let fixture: Fixture
    let address: MapLinkAddress

    init() throws {
        let url = try #require(Bundle(for: BundleMarker.self).url(forResource: "map-link", withExtension: "json"))
        fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        address = try #require(MapLinkAddress(url: fixture.webURL))
    }

    @Test func readsTheLinksAndroidAndTheRelayMake() {
        #expect(address.id == fixture.id)
        #expect(address.key.base64URL == fixture.key)
        #expect(MapLinkAddress(url: fixture.appURL) == address)
    }

    @Test func opensGalleryListingsFromTheWebsiteAndTheAppButton() throws {
        let relay = MapGalleryRelay(relayBaseURL: "wss://circles.ktgk.app")
        let listing = GalleryListing()
        let url = try #require(relay.url(for: listing))
        #expect(relay.galleryURL?.absoluteString == "https://circles.ktgk.app/gallery")
        #expect(url.absoluteString == "https://circles.ktgk.app/gallery/\(listing.id)")
        #expect(GalleryListing.id(in: url) == listing.id)
        let appURL = try #require(URL(string: "circles-app://gallery?i=\(listing.id)"))
        #expect(GalleryListing.id(in: appURL) == listing.id)
    }

    @Test func ignoresLinksThatAreNotGalleryListings() throws {
        for link in [
            "https://circles.ktgk.app/gallery",
            "https://circles.ktgk.app/gallery/1234",
            "https://circles.ktgk.app/gallery/\(fixture.id)/preview.svg",
            "https://circles.ktgk.app/g/\(fixture.id).json",
            "http://circles.ktgk.app/gallery/\(fixture.id)",
            "https://example.com/gallery/\(fixture.id)"
        ] {
            let url = try #require(URL(string: link))
            #expect(GalleryListing.id(in: url) == nil)
        }
    }

    @Test func opensWhatEitherAppSealed() throws {
        #expect(try address.open(fixture.sealedByAndroid) == Data(fixture.plaintext.utf8))
        #expect(try address.open(fixture.sealedByIOS) == Data(fixture.plaintext.utf8))
    }

    @Test func refusesTheLongerKeysAndroidOnceMade() throws {
        let key = String(repeating: "A", count: 43)
        let url = try #require(URL(string: "https://circles.ktgk.app/m/\(fixture.id)#\(key)"))
        #expect(MapLinkAddress(url: url) == nil)
    }
}
