import CoreMedia
import CoreVideo
import SwiftUI

@MainActor
enum GuidePictureInPictureFrame {

    static let scale: CGFloat = 4.0

    static func make(of view: some View, size: CGSize) -> CMSampleBuffer? {
        guard let pixelBuffer = pixelBuffer(of: view, size: size),
              let format = try? CMVideoFormatDescription(imageBuffer: pixelBuffer),
              let sampleBuffer = try? CMSampleBuffer(
                  imageBuffer: pixelBuffer, formatDescription: format,
                  sampleTiming: CMSampleTimingInfo(
                      duration: .invalid, presentationTimeStamp: .zero, decodeTimeStamp: .invalid
                  )
              ) else { return nil }
        sampleBuffer.sampleAttachments[0][.displayImmediately] = true
        return sampleBuffer
    }

    private static func pixelBuffer(of view: some View, size: CGSize) -> CVPixelBuffer? {
        let width = Int(size.width * scale)
        let height = Int(size.height * scale)
        var buffer: CVPixelBuffer?
        let attributes: [CFString: Any] = [
            kCVPixelBufferIOSurfacePropertiesKey: [CFString: Any](),
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]
        CVPixelBufferCreate(
            nil, width, height, kCVPixelFormatType_32BGRA, attributes as CFDictionary, &buffer
        )
        guard let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }
        context.scaleBy(x: scale, y: scale)
        // Drawn on the CPU, since the GPU is off limits to an app in the background.
        ImageRenderer(content: view).render(rasterizationScale: scale) { _, draw in
            draw(context)
        }
        return buffer
    }
}
