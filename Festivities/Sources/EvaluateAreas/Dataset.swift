import CoreGraphics
import Foundation
import ImageIO

struct Dataset {

    struct Entry: Decodable {
        let fold: Int
    }

    let directory: URL
    let entries: [String: Entry]

    init(directory: URL) throws {
        self.directory = directory
        let labels = try Data(contentsOf: directory.appending(path: "labels.json"))
        entries = try JSONDecoder().decode([String: Entry].self, from: labels)
    }

    func image(named name: String) -> CGImage? {
        let url = directory.appending(path: "images/\(name).png")
        return CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
    }
}
