import CoreGraphics

extension VectorPDFDetector {

    static func rotated(_ rect: CGRect, in size: CGSize, clockwiseTurns: Int) -> CGRect {
        switch clockwiseTurns {
        case 1: CGRect(x: size.height - rect.maxY, y: rect.minX, width: rect.height, height: rect.width)
        case 2: CGRect(x: size.width - rect.maxX, y: size.height - rect.maxY, width: rect.width, height: rect.height)
        case 3: CGRect(x: rect.minY, y: size.width - rect.maxX, width: rect.height, height: rect.width)
        default: rect
        }
    }

    static func rotated(_ image: CGImage, clockwiseTurns: Int) -> CGImage? {
        let isSideways = clockwiseTurns % 2 == 1
        let width = isSideways ? image.height : image.width
        let height = isSideways ? image.width : image.height
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.translateBy(x: CGFloat(width) / 2, y: CGFloat(height) / 2)
        context.rotate(by: -CGFloat(clockwiseTurns) * .pi / 2)
        context.draw(image, in: CGRect(
            x: -CGFloat(image.width) / 2, y: -CGFloat(image.height) / 2,
            width: CGFloat(image.width), height: CGFloat(image.height)
        ))
        return context.makeImage()
    }
}
