import CoreGraphics
import Vision

enum MapTextReader {

    static func read(_ image: CGImage, adding known: [TextObservation]) -> [TextObservation] {
        known + read(image).filter { line in
            let core = line.rect.insetBy(dx: line.rect.width * 0.1, dy: line.rect.height * 0.3)
            return !known.contains { $0.rect.intersects(core) }
        }
    }

    static func read(_ image: CGImage) -> [TextObservation] {
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["ja-JP", "en-US"]
        request.usesLanguageCorrection = false
        request.minimumTextHeight = 0.002
        try? VNImageRequestHandler(cgImage: image).perform([request])
        let width = CGFloat(image.width), height = CGFloat(image.height)
        return (request.results ?? []).flatMap { line -> [TextObservation] in
            guard let best = line.topCandidates(1).first else { return [] }
            return best.string.split(whereSeparator: \.isWhitespace).map { word in
                let found = try? best.boundingBox(for: word.startIndex..<word.endIndex)
                let box = found?.boundingBox ?? line.boundingBox
                return TextObservation(
                    text: String(word),
                    rect: CGRect(
                        x: box.minX * width, y: (1 - box.maxY) * height,
                        width: box.width * width, height: box.height * height
                    ),
                    source: .visionOCR,
                    confidence: best.confidence
                )
            }
        }
    }
}
