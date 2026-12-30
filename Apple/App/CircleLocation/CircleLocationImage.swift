import CoreTransferable
import UIKit
import UniformTypeIdentifiers

struct CircleLocationImage: Transferable {
    let image: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { value in
            guard let png = value.image.pngData() else { throw CocoaError(.fileWriteUnknown) }
            return png
        }
        .suggestedFileName("CiRCLES.png")
    }
}
