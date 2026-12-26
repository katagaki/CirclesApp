import SwiftUI

struct CanvasTextView: View {
    let element: TextElement

    var body: some View {
        if let image = renderedImage {
            Image(uiImage: image)
        }
    }

    private var renderedImage: UIImage? {
        let attrs = CircleCutRenderer().textAttributes(for: element)
        let str = element.content as NSString
        let size = str.boundingRect(
            with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil
        ).integral.size
        guard size.width > 0, size.height > 0 else { return nil }

        // Add padding for shadow overflow
        let padding: CGFloat = element.shadow.enabled
            ? element.shadow.radius * 2 + max(abs(element.shadow.offsetX), abs(element.shadow.offsetY))
            : 0
        let renderSize = CGSize(
            width: size.width + padding * 2,
            height: size.height + padding * 2
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = UITraitCollection.current.displayScale
        format.opaque = false

        let renderer = UIGraphicsImageRenderer(size: renderSize, format: format)
        return renderer.image { _ in
            str.draw(in: CGRect(origin: CGPoint(x: padding, y: padding), size: size), withAttributes: attrs)
        }
    }
}
