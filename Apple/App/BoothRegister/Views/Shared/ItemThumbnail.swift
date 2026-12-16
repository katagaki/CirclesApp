import SwiftUI
import ImageIO

struct ItemThumbnail: View {
    var name: String
    var photoData: Data?
    var size: CGFloat = 44
    var cornerRadius: CGFloat = 10

    @Environment(\.displayScale) private var displayScale
    @State private var thumbnail: UIImage?
    private static let cache = NSCache<NSString, UIImage>()

    private var pixels: Int { Int(ceil(size * displayScale)) }

    var body: some View {
        Group {
            if let uiImage = thumbnail {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(Self.color(for: name).gradient)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: "\(photoData?.hashValue ?? 0)-\(pixels)") {
            thumbnail = nil
            guard let data = photoData else { return }
            let limit = pixels
            let key = "\(data.hashValue)-\(limit)" as NSString
            if let cached = Self.cache.object(forKey: key) {
                thumbnail = cached
                return
            }
            let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceThumbnailMaxPixelSize: limit
                ]
                guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
                return UIImage(cgImage: cgImage)
            }.value
            guard !Task.isCancelled, let image else { return }
            Self.cache.setObject(image, forKey: key)
            thumbnail = image
        }
    }

    static func color(for name: String) -> Color {
        let idx = abs(Int(name.unicodeScalars.first?.value ?? 0)) % palette.count
        return Color(hex: palette[idx])
    }

    private static let palette: [String] = [
        "#C7372A", "#1F5AA6", "#1E8A38", "#A07300",
        "#6A3FB0", "#B43374", "#9C5F00", "#1A6E5E"
    ]
}
