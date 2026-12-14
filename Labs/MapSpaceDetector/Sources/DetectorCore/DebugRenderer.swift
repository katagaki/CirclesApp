import AppKit
import CoreGraphics
import Foundation

public enum DebugRenderer {

    public static func renderOverlay(image: CGImage, result: DetectionResult, to url: URL) throws {
        let w = image.width
        let h = image.height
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
            throw NSError(domain: "DebugRenderer", code: 1)
        }

        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        // Flip to top-left origin for overlays
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)

        // Island outlines
        ctx.setLineWidth(2.5)
        ctx.setStrokeColor(CGColor(red: 0.1, green: 0.45, blue: 0.95, alpha: 0.8))
        for island in result.islands {
            ctx.stroke(island.bounds.insetBy(dx: -3, dy: -3))
        }

        // Detected cells colored by confidence
        for cell in result.cells {
            let fill: CGColor
            let stroke: CGColor
            switch cell.confidence {
            case .verified:
                fill = CGColor(red: 0.1, green: 0.78, blue: 0.35, alpha: 0.28)
                stroke = CGColor(red: 0.05, green: 0.6, blue: 0.25, alpha: 0.9)
            case .inferred:
                fill = CGColor(red: 0.98, green: 0.65, blue: 0.1, alpha: 0.30)
                stroke = CGColor(red: 0.85, green: 0.45, blue: 0.0, alpha: 0.9)
            case .unnumbered:
                fill = CGColor(red: 0.9, green: 0.2, blue: 0.2, alpha: 0.25)
                stroke = CGColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 0.9)
            }
            ctx.setFillColor(fill)
            ctx.fill(cell.rect)
            ctx.setLineWidth(1.2)
            ctx.setStrokeColor(stroke)
            ctx.stroke(cell.rect)
        }

        // Text observations
        ctx.setLineWidth(1.0)
        ctx.setStrokeColor(CGColor(red: 0.65, green: 0.15, blue: 0.9, alpha: 0.7))
        for obs in result.textObservations {
            ctx.stroke(obs.rect)
        }

        // Draw inferred codes on cells
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: max(9, result.modalCellSize.height * 0.28), weight: .bold),
            .foregroundColor: NSColor(calibratedRed: 0.05, green: 0.25, blue: 0.1, alpha: 1)
        ]
        for cell in result.cells {
            guard let code = cell.displayCode else { continue }
            let str = NSAttributedString(string: code, attributes: attrs)
            let sz = str.size()
            str.draw(at: CGPoint(x: cell.rect.midX - sz.width * 0.5, y: cell.rect.midY - sz.height * 0.5))
        }
        NSGraphicsContext.restoreGraphicsState()

        guard let out = ctx.makeImage() else { throw NSError(domain: "DebugRenderer", code: 2) }
        let rep = NSBitmapImageRep(cgImage: out)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "DebugRenderer", code: 3)
        }
        try png.write(to: url)
    }
}
