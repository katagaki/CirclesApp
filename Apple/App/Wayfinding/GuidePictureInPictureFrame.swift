import Accelerate
import CoreMedia
import CoreVideo
import SwiftUI

@MainActor
enum GuidePictureInPictureFrame {

    static let scale: CGFloat = 4.0
    static let blurDiameter: CGFloat = 40.0

    static func make(
        of view: some View, size: CGSize, topBar: some View, topBarHeight: CGFloat
    ) -> CMSampleBuffer? {
        guard let pixelBuffer = pixelBuffer(
                  of: view, size: size, topBar: topBar, topBarHeight: topBarHeight
              ),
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

    private static func pixelBuffer(
        of view: some View, size: CGSize, topBar: some View, topBarHeight: CGFloat
    ) -> CVPixelBuffer? {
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
        blurTop(of: buffer, height: Int(topBarHeight * scale))
        context.translateBy(x: 0.0, y: size.height - topBarHeight)
        ImageRenderer(content: topBar.frame(width: size.width)).render(rasterizationScale: scale) { _, draw in
            draw(context)
        }
        return buffer
    }

    /// Stands in for `Material`, which has nothing to blur when drawn off screen.
    private static func blurTop(of buffer: CVPixelBuffer, height: Int) {
        guard let pixels = CVPixelBufferGetBaseAddress(buffer) else { return }
        let width = vImagePixelCount(CVPixelBufferGetWidth(buffer))
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        var source = vImage_Buffer(
            data: pixels, height: vImagePixelCount(CVPixelBufferGetHeight(buffer)), width: width, rowBytes: rowBytes
        )
        var bar = vImage_Buffer(data: pixels, height: vImagePixelCount(height), width: width, rowBytes: rowBytes)
        let copy = UnsafeMutableRawPointer.allocate(byteCount: rowBytes * height, alignment: 16)
        defer { copy.deallocate() }
        var blurred = vImage_Buffer(data: copy, height: bar.height, width: width, rowBytes: rowBytes)
        let kernel = UInt32(blurDiameter * scale) | 1
        let error = vImageTentConvolve_ARGB8888(
            &source, &blurred, nil, 0, 0, kernel, kernel, nil, vImage_Flags(kvImageEdgeExtend)
        )
        guard error == kvImageNoError else { return }
        vImageCopyBuffer(&blurred, &bar, 4, vImage_Flags(kvImageNoFlags))
    }
}
