import AppKit
import CoreGraphics
import Foundation

public enum SyntheticMapGenerator {

    public static func generatePDF(to url: URL) throws {
        var mediaBox = CGRect(x: 0, y: 0, width: 800, height: 600)
        guard let consumer = CGDataConsumer(url: url as CFURL),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw NSError(domain: "SyntheticMapGenerator", code: 1)
        }

        ctx.beginPDFPage(nil)
        drawMap(in: ctx, size: mediaBox.size, flippedTopLeft: false)
        ctx.endPDFPage()
        ctx.closePDF()
    }

    public static func generatePNG(to url: URL, scale: CGFloat = 2.0) throws {
        let size = CGSize(width: 800, height: 600)
        let w = Int(size.width * scale)
        let h = Int(size.height * scale)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "SyntheticMapGenerator", code: 2)
        }
        ctx.scaleBy(x: scale, y: scale)
        drawMap(in: ctx, size: size, flippedTopLeft: false)
        guard let image = ctx.makeImage() else {
            throw NSError(domain: "SyntheticMapGenerator", code: 3)
        }
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "SyntheticMapGenerator", code: 4)
        }
        try data.write(to: url)
    }

    private static func drawMap(in ctx: CGContext, size: CGSize, flippedTopLeft: Bool) {
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))

        // Hall outer wall
        ctx.setStrokeColor(CGColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1))
        ctx.setLineWidth(3.0)
        ctx.stroke(CGRect(x: 30, y: 30, width: size.width - 60, height: size.height - 60))

        let cellW: CGFloat = 24
        let cellH: CGFloat = 24
        let blocks = ["あ", "い", "う", "え"]
        let startX: CGFloat = 110
        let islandSpacing: CGFloat = 155
        let islandTopY: CGFloat = 130 // top-left coordinates

        // 4 double-sided vertical islands (2 cols x 10 rows = 20 spaces each)
        for (bIdx, blockName) in blocks.enumerated() {
            let x0 = startX + CGFloat(bIdx) * islandSpacing

            for row in 0..<10 {
                let yTop = islandTopY + CGFloat(row) * cellH
                let leftRect = rectInPDF(x: x0, yTop: yTop, w: cellW, h: cellH, pageHeight: size.height)
                let rightRect = rectInPDF(x: x0 + cellW, yTop: yTop, w: cellW, h: cellH, pageHeight: size.height)

                ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
                ctx.setStrokeColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1))
                ctx.setLineWidth(1.2)
                ctx.fill(leftRect)
                ctx.stroke(leftRect)
                ctx.fill(rightRect)
                ctx.stroke(rightRect)

                let leftNum = row + 1
                let rightNum = 20 - row
                if [1, 5, 10].contains(leftNum) {
                    drawText(String(format: "%02d", leftNum), in: leftRect, fontSize: 9, color: .black, ctx: ctx)
                }
                if [11, 15, 20].contains(rightNum) {
                    drawText(String(format: "%02d", rightNum), in: rightRect, fontSize: 9, color: .black, ctx: ctx)
                }
            }

            // Block letter above the island
            let labelRect = rectInPDF(x: x0 + 8, yTop: islandTopY - 36, w: 32, h: 28, pageHeight: size.height)
            drawText(blockName, in: labelRect, fontSize: 22, color: NSColor(calibratedRed: 0.05, green: 0.55, blue: 0.2, alpha: 1), ctx: ctx)
        }

        // Top horizontal wall row (block A, 12 spaces: 01..12)
        let wallStartX: CGFloat = 160
        let wallYTop: CGFloat = 460
        for col in 0..<12 {
            let r = rectInPDF(x: wallStartX + CGFloat(col) * cellW, yTop: wallYTop, w: cellW, h: cellH, pageHeight: size.height)
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.setStrokeColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1))
            ctx.setLineWidth(1.2)
            ctx.fill(r)
            ctx.stroke(r)
            let num = col + 1
            if [1, 6, 12].contains(num) {
                drawText(String(format: "%02d", num), in: r, fontSize: 9, color: .black, ctx: ctx)
            }
        }
        let wallLabelRect = rectInPDF(x: wallStartX - 38, yTop: wallYTop - 2, w: 30, h: 28, pageHeight: size.height)
        drawText("A", in: wallLabelRect, fontSize: 22, color: NSColor(calibratedRed: 0.05, green: 0.55, blue: 0.2, alpha: 1), ctx: ctx)
    }

    private static func rectInPDF(x: CGFloat, yTop: CGFloat, w: CGFloat, h: CGFloat, pageHeight: CGFloat) -> CGRect {
        CGRect(x: x, y: pageHeight - yTop - h, width: w, height: h)
    }

    private static func drawText(_ text: String, in rect: CGRect, fontSize: CGFloat, color: NSColor, ctx: CGContext) {
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: fontSize),
            .foregroundColor: color
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let strSize = attrStr.size()
        let drawPt = CGPoint(
            x: rect.midX - strSize.width * 0.5,
            y: rect.midY - strSize.height * 0.5
        )
        attrStr.draw(at: drawPt)
        NSGraphicsContext.restoreGraphicsState()
    }
}
