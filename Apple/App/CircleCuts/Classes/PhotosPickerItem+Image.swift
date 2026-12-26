import PhotosUI
import SwiftUI

extension PhotosPickerItem {
    func loadImage() async throws -> UIImage {
        guard let data = try await loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return image
    }
}
