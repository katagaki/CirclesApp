import Foundation
import ORBiT

struct CustomEventGalleryEntry: Codable, Hashable, Sendable {
    var listing: GalleryListing
    var source: URL
    var eventDate: Date
}
