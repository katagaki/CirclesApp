import AppKit
import CoreGraphics
import Foundation

public enum GlyphVocabulary {
    // 0 = non-glyph / empty
    // 1..26 = A..Z
    // 27..72 = あ..ん (46 standard hiragana)
    // 73..118 = ア..ン (46 standard katakana)
    public static let blockClasses: [String] = {
        var list = [""]
        for scalar in UnicodeScalar("A").value...UnicodeScalar("Z").value {
            list.append(String(UnicodeScalar(scalar)!))
        }
        let hiragana = "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん"
        let katakana = "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン"
        for ch in hiragana { list.append(String(ch)) }
        for ch in katakana { list.append(String(ch)) }
        return list
    }()
}

public struct NumberSample: Sendable {
    public let pixels: [Float] // 24x24 ink intensity [0, 1]
    public let lengthClass: Int // 0 = empty, 1 = 1-digit, 2 = 2-digit, 3 = 3-digit
    public let d0: Int
    public let d1: Int
    public let d2: Int
}

public struct BlockSample: Sendable {
    public let pixels: [Float] // 24x24 ink intensity [0, 1]
    public let classIndex: Int
}

public enum SyntheticGlyphDataset {

    private static let fontNames: [String] = [
        "HiraginoSans-W3",
        "HiraginoSans-W4",
        "HiraginoSans-W6",
        "HiraginoSans-W7",
        "HiraMaruProN-W4",
        "Helvetica",
        "Helvetica-Bold",
        "HelveticaNeue",
        "HelveticaNeue-Medium",
        "HelveticaNeue-Bold",
        "ArialMT",
        "Arial-BoldMT",
        "ArialNarrow",
        "ArialNarrow-Bold"
    ]

    private static let jpFontNames: [String] = [
        "HiraginoSans-W3",
        "HiraginoSans-W4",
        "HiraginoSans-W5",
        "HiraginoSans-W6",
        "HiraginoSans-W7",
        "HiraginoSans-W8",
        "HiraMaruProN-W4"
    ]

    public static func generateNumberSamples(count: Int, seed: UInt64 = 101) -> [NumberSample] {
        var rng = SeededRNG(seed: seed)
        var samples: [NumberSample] = []
        samples.reserveCapacity(count)

        for i in 0..<count {
            let mode = i % 20
            let text: String
            let lenClass: Int
            var d0 = 0, d1 = 0, d2 = 0

            if mode == 0 {
                // Empty cell
                text = ""
                lenClass = 0
            } else if mode <= 5 {
                // 1-digit: 1..9
                let n = Int(rng.next() % 9) + 1
                text = "\(n)"
                lenClass = 1
                d0 = n
            } else if mode <= 17 {
                // 2-digit: 01..99 (with leading zero 01..09 included)
                let n = Int(rng.next() % 99) + 1
                if n < 10 {
                    text = String(format: "%02d", n)
                    d0 = 0
                    d1 = n
                } else {
                    text = "\(n)"
                    d0 = n / 10
                    d1 = n % 10
                }
                lenClass = 2
            } else {
                // 3-digit: 100..120 (e.g. Bunfuri has 100!)
                let n = 100 + Int(rng.next() % 21)
                text = "\(n)"
                lenClass = 3
                d0 = n / 100
                d1 = (n / 10) % 10
                d2 = n % 10
            }

            let fontName = fontNames[Int(rng.next() % UInt64(fontNames.count))]
            let pixels = renderCellNumber(text: text, fontName: fontName, rng: &rng)
            samples.append(NumberSample(pixels: pixels, lengthClass: lenClass, d0: d0, d1: d1, d2: d2))
        }
        return samples
    }

    public static func generateBlockSamples(perClass: Int = 32, seed: UInt64 = 202) -> [BlockSample] {
        var rng = SeededRNG(seed: seed)
        let classes = GlyphVocabulary.blockClasses
        var samples: [BlockSample] = []
        samples.reserveCapacity(classes.count * perClass)

        for (clsIdx, glyph) in classes.enumerated() {
            let n = clsIdx == 0 ? perClass * 2 : perClass
            for _ in 0..<n {
                let isLatin = clsIdx >= 1 && clsIdx <= 26
                let pool = isLatin ? fontNames : jpFontNames
                let fontName = pool[Int(rng.next() % UInt64(pool.count))]
                let pixels = renderBlockGlyph(glyph: glyph, fontName: fontName, rng: &rng)
                samples.append(BlockSample(pixels: pixels, classIndex: clsIdx))
            }
        }
        return samples
    }

    private static func renderCellNumber(text: String, fontName: String, rng: inout SeededRNG) -> [Float] {
        // Render at a realistic native cell pixel size (13..28 px), then resample to 24x24.
        let nativeSize = 13 + Int(rng.next() % 16)
        let w = nativeSize
        let h = nativeSize

        var buf = [UInt8](repeating: 255, count: w * h)
        let bg = CGFloat(0.90 + rng.nextFloat() * 0.10)
        let ink = CGFloat(rng.nextFloat() * 0.30)

        buf.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(
                data: ptr.baseAddress,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }

            ctx.setFillColor(gray: bg, alpha: 1.0)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

            // Optional thin border fragments on edges (simulating imperfect cell inset)
            if rng.nextFloat() < 0.65 {
                ctx.setStrokeColor(gray: CGFloat(0.1 + rng.nextFloat() * 0.35), alpha: 1.0)
                ctx.setLineWidth(CGFloat(0.6 + rng.nextFloat() * 1.2))
                ctx.stroke(CGRect(x: 0.2, y: 0.2, width: CGFloat(w) - 0.4, height: CGFloat(h) - 0.4))
            }

            if !text.isEmpty {
                let baseScale: CGFloat = switch text.count {
                case 1: 0.56 + CGFloat(rng.nextFloat()) * 0.26
                case 2: 0.46 + CGFloat(rng.nextFloat()) * 0.26
                default: 0.36 + CGFloat(rng.nextFloat()) * 0.20
                }
                let fontSize = CGFloat(h) * baseScale
                let font = NSFont(name: fontName, size: fontSize) ?? NSFont.systemFont(ofSize: fontSize)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: NSColor(white: ink, alpha: 1.0)
                ]
                let attrStr = NSAttributedString(string: text, attributes: attrs)
                let sz = attrStr.size()
                let squeezeX = sz.width > CGFloat(w) * 0.86 ? (CGFloat(w) * 0.84 / sz.width) : 1.0
                let jitterX = CGFloat(rng.nextFloat() * 2.4 - 1.2)
                let jitterY = CGFloat(rng.nextFloat() * 2.4 - 1.2)

                ctx.saveGState()
                ctx.translateBy(x: CGFloat(w) * 0.5 + jitterX, y: CGFloat(h) * 0.5 + jitterY)
                ctx.scaleBy(x: squeezeX, y: 1.0)
                let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = nsCtx
                attrStr.draw(at: CGPoint(x: -sz.width * 0.5, y: -sz.height * 0.5))
                NSGraphicsContext.restoreGraphicsState()
                ctx.restoreGState()
            }
        }

        return resampleTo24x24Ink(gray: buf, width: w, height: h)
    }

    private static func renderBlockGlyph(glyph: String, fontName: String, rng: inout SeededRNG) -> [Float] {
        let size = 24
        var buf = [UInt8](repeating: 255, count: size * size)
        let bg = CGFloat(0.92 + rng.nextFloat() * 0.08)
        let ink = CGFloat(rng.nextFloat() * 0.35)

        buf.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(
                data: ptr.baseAddress,
                width: size,
                height: size,
                bitsPerComponent: 8,
                bytesPerRow: size,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }

            ctx.setFillColor(gray: bg, alpha: 1.0)
            ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

            if glyph.isEmpty {
                // Random noise/line fragment for empty/negative class
                if rng.nextFloat() < 0.6 {
                    ctx.setStrokeColor(gray: ink, alpha: 1.0)
                    ctx.setLineWidth(CGFloat(1.0 + rng.nextFloat() * 2.0))
                    let y = CGFloat(rng.nextFloat() * 24)
                    ctx.move(to: CGPoint(x: 0, y: y))
                    ctx.addLine(to: CGPoint(x: 24, y: y))
                    ctx.strokePath()
                }
            } else {
                let fontSize = CGFloat(14.0 + rng.nextFloat() * 7.5)
                let font = NSFont(name: fontName, size: fontSize) ?? NSFont.boldSystemFont(ofSize: fontSize)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: NSColor(white: ink, alpha: 1.0)
                ]
                let attrStr = NSAttributedString(string: glyph, attributes: attrs)
                let sz = attrStr.size()
                let jx = CGFloat(rng.nextFloat() * 3.0 - 1.5)
                let jy = CGFloat(rng.nextFloat() * 3.0 - 1.5)

                let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = nsCtx
                attrStr.draw(at: CGPoint(x: (24 - sz.width) * 0.5 + jx, y: (24 - sz.height) * 0.5 + jy))
                NSGraphicsContext.restoreGraphicsState()
            }
        }

        return buf.map { 1.0 - Float($0) / 255.0 }
    }

    public static func resampleTo24x24Ink(gray: [UInt8], width: Int, height: Int) -> [Float] {
        var out = [Float](repeating: 0, count: 24 * 24)
        let sx = Float(width) / 24.0
        let sy = Float(height) / 24.0
        for oy in 0..<24 {
            let fy = (Float(oy) + 0.5) * sy - 0.5
            let y0 = max(0, min(height - 1, Int(floor(fy))))
            let y1 = min(height - 1, y0 + 1)
            let wy = max(0, min(1, fy - Float(y0)))
            for ox in 0..<24 {
                let fx = (Float(ox) + 0.5) * sx - 0.5
                let x0 = max(0, min(width - 1, Int(floor(fx))))
                let x1 = min(width - 1, x0 + 1)
                let wx = max(0, min(1, fx - Float(x0)))

                let v00 = Float(gray[y0 * width + x0])
                let v10 = Float(gray[y0 * width + x1])
                let v01 = Float(gray[y1 * width + x0])
                let v11 = Float(gray[y1 * width + x1])
                let top = v00 + (v10 - v00) * wx
                let bot = v01 + (v11 - v01) * wx
                let val = top + (bot - top) * wy
                out[oy * 24 + ox] = 1.0 - val / 255.0
            }
        }
        return out
    }
}
