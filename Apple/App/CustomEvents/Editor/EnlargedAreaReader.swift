import CoreGraphics

struct EnlargedAreaReader {

    private struct Slot {
        let area: CGRect
        let frame: CGRect
    }

    let image: CGImage
    let imageScale: CGFloat

    private let sheetSide: CGFloat = 1800
    private let gap: CGFloat = 48
    private let shortSide: CGFloat = 110
    private let longSide: CGFloat = 420

    init(image: CGImage, imageScale: CGFloat = 1) {
        self.image = image
        self.imageScale = imageScale
    }

    func read(_ areas: [CGRect]) -> [TextObservation] {
        sheets(for: areas).flatMap { slots in
            draw(slots).map { sheet in
                MapTextReader.read(sheet).compactMap { text in locate(text, in: slots) }
            } ?? []
        }
    }

    private func sheets(for areas: [CGRect]) -> [[Slot]] {
        var sheets: [[Slot]] = []
        var slots: [Slot] = []
        var origin = CGPoint(x: gap, y: gap)
        var rowHeight: CGFloat = 0
        for area in areas where !area.isEmpty {
            let scale = min(5, shortSide / min(area.width, area.height), longSide / max(area.width, area.height))
            let size = CGSize(width: area.width * scale, height: area.height * scale)
            if origin.x + size.width + gap > sheetSide {
                origin = CGPoint(x: gap, y: origin.y + rowHeight + gap)
                rowHeight = 0
            }
            if origin.y + size.height + gap > sheetSide {
                sheets.append(slots)
                slots = []
                origin = CGPoint(x: gap, y: gap)
                rowHeight = 0
            }
            slots.append(Slot(area: area, frame: CGRect(origin: origin, size: size)))
            origin.x += size.width + gap
            rowHeight = max(rowHeight, size.height)
        }
        return slots.isEmpty ? sheets : sheets + [slots]
    }

    private func draw(_ slots: [Slot]) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: Int(sheetSide), height: Int(sheetSide), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: sheetSide, height: sheetSide))
        context.interpolationQuality = .high
        for slot in slots {
            let source = slot.area.applying(.init(scaleX: imageScale, y: imageScale)).integral
            guard let crop = image.cropping(to: source) else { continue }
            var frame = slot.frame
            frame.origin.y = sheetSide - slot.frame.maxY
            context.draw(crop, in: frame)
        }
        return context.makeImage()
    }

    private func locate(_ text: TextObservation, in slots: [Slot]) -> TextObservation? {
        guard let slot = slots.first(where: { $0.frame.insetBy(dx: -4, dy: -4).contains(text.rect.center) }) else {
            return nil
        }
        let scale = slot.frame.width / slot.area.width
        return TextObservation(
            text: text.text,
            rect: CGRect(
                x: slot.area.minX + (text.rect.minX - slot.frame.minX) / scale,
                y: slot.area.minY + (text.rect.minY - slot.frame.minY) / scale,
                width: text.rect.width / scale, height: text.rect.height / scale
            ),
            source: .visionOCR,
            confidence: text.confidence
        )
    }
}
