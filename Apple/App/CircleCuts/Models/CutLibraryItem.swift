import Foundation

struct CutLibraryItem: Identifiable, Hashable {
    let id: UUID
    let url: URL
    var circleName: String
    var spaceNumber: String
    var canvasSize: CGSize
    var createdAt: Date
    var updatedAt: Date

    var thumbnailURL: URL {
        url.appendingPathComponent("Thumbnail.jpg")
    }
}
