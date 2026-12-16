import UIKit

nonisolated extension CircleCutRenderer {

    func drawImage(_ uiImage: UIImage, in rect: CGRect, context: CGContext, element: ImageElement, canvasSize: CGSize) {
        let imgSize = uiImage.size
        guard imgSize.width > 0, imgSize.height > 0 else { return }
        let scale = max(rect.width / imgSize.width, rect.height / imgSize.height)
        let scaledW = imgSize.width * scale
        let scaledH = imgSize.height * scale
        let drawRect = CGRect(
            x: rect.minX + (rect.width - scaledW) / 2,
            y: rect.minY + (rect.height - scaledH) / 2,
            width: scaledW,
            height: scaledH
        )
        uiImage.draw(in: drawRect)
    }

    func drawOverlayImage(_ uiImage: UIImage, element: ImageElement, canvasSize: CGSize, context: CGContext) {
        let centerX = element.position.x * canvasSize.width
        let centerY = element.position.y * canvasSize.height
        guard uiImage.size.width > 0, uiImage.size.height > 0 else { return }
        let baseSize = min(canvasSize.width, canvasSize.height) * 0.4
        let width = uiImage.size.width / uiImage.size.height * baseSize * element.scale
        let height = baseSize * element.scale

        context.saveGState()
        context.translateBy(x: centerX, y: centerY)
        context.rotate(by: element.rotation * .pi / 180)

        if element.shadow.enabled {
            context.setShadow(
                offset: CGSize(width: element.shadow.offsetX, height: element.shadow.offsetY),
                blur: element.shadow.radius,
                color: element.shadow.color.uiColor.cgColor
            )
        }

        uiImage.draw(in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
        context.restoreGState()
    }

    func drawTextElement(_ element: TextElement, canvasSize: CGSize, context: CGContext) {
        let centerX = element.position.x * canvasSize.width
        let centerY = element.position.y * canvasSize.height
        let font = UIFont(name: element.fontName, size: element.fontSize) ?? UIFont.systemFont(ofSize: element.fontSize)

        context.saveGState()
        context.translateBy(x: centerX, y: centerY)
        context.rotate(by: element.rotation * .pi / 180)

        var attrs = buildTextAttributes(element: element, font: font)
        let paragraph = NSMutableParagraphStyle()
        switch element.alignment {
        case .leading: paragraph.alignment = .left
        case .trailing: paragraph.alignment = .right
        default: paragraph.alignment = .center
        }
        attrs[.paragraphStyle] = paragraph
        let str = element.content as NSString
        let size = str.boundingRect(
            with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil
        ).integral.size
        str.draw(in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height),
                 withAttributes: attrs)

        context.restoreGState()
    }

    func drawShapeElement(_ element: ShapeElement, canvasSize: CGSize, context: CGContext) {
        let centerX = element.position.x * canvasSize.width
        let centerY = element.position.y * canvasSize.height
        let width = element.size.width * canvasSize.width * element.scale
        let height = element.size.height * canvasSize.height * element.scale
        var rect = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
        if element.shapeKind == .square || element.shapeKind == .circle {
            let side = min(width, height)
            rect = CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
        }

        context.saveGState()
        context.translateBy(x: centerX, y: centerY)
        context.rotate(by: element.rotation * .pi / 180)

        let path = shapePath(for: element.shapeKind, in: rect)

        context.addPath(path)
        context.setFillColor(element.fillColor.uiColor.cgColor)
        context.fillPath()

        if element.strokeWidth > 0 {
            let inset = min(element.strokeWidth, rect.width, rect.height) / 2
            context.addPath(shapePath(for: element.shapeKind, in: rect.insetBy(dx: inset, dy: inset)))
            context.setStrokeColor(element.strokeColor.uiColor.cgColor)
            context.setLineWidth(inset * 2)
            context.strokePath()
        }

        context.restoreGState()
    }

    private func buildTextAttributes(element: TextElement, font: UIFont) -> [NSAttributedString.Key: Any] {
        var attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: element.color.uiColor
        ]
        if element.outline.enabled {
            attrs[.strokeColor] = element.outline.color.uiColor
            attrs[.strokeWidth] = -element.outline.width
        }
        if element.shadow.enabled {
            let shadow = NSShadow()
            shadow.shadowColor = element.shadow.color.uiColor
            shadow.shadowBlurRadius = element.shadow.radius
            shadow.shadowOffset = CGSize(width: element.shadow.offsetX, height: element.shadow.offsetY)
            attrs[.shadow] = shadow
        }
        return attrs
    }

    private func shapePath(for kind: ShapeKind, in rect: CGRect) -> CGPath {
        switch kind {
        case .square, .rectangle:
            return CGPath(rect: rect, transform: nil)
        case .circle, .ellipse:
            return CGPath(ellipseIn: rect, transform: nil)
        case .triangle:
            return trianglePath(in: rect)
        case .star:
            return starPath(in: rect, points: 5)
        case .pentagon:
            return polygonPath(in: rect, sides: 5)
        case .hexagon:
            return polygonPath(in: rect, sides: 6)
        }
    }
}
