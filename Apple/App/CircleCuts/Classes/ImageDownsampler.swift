import ImageIO
import UIKit

enum ImageDownsampler {

    nonisolated(unsafe) private static let cache = NSCache<NSString, UIImage>()

    static func displayImage(for element: ImageElement, maxPixelSize: CGFloat) -> UIImage? {
        // Round to 100px buckets so small size changes reuse the cached image
        let bucket = max(Int(ceil(maxPixelSize / 100.0)) * 100, 100)
        let key = "\(element.id)-\(element.imageData.count)-\(bucket)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let image = downsample(data: element.imageData, maxPixelSize: CGFloat(bucket))
            ?? element.uiImage
        if let image {
            cache.setObject(image, forKey: key)
        }
        return image
    }

    static func downsample(data: Data, maxPixelSize: CGFloat) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }
        let downsampleOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
