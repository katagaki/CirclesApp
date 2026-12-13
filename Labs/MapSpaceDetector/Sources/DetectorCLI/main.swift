import DetectorCore
import Foundation

@main
struct DetectorCLI {
    static func main() throws {
        let args = Array(CommandLine.arguments.dropFirst())
        var config = DetectionConfig()
        var inputURL: URL?
        var outOverlayURL: URL?
        var outDBURL: URL?
        var generateSynthetic: String?

        var i = 0
        while i < args.count {
            switch args[i] {
            case "--synthetic-pdf":
                i += 1
                if i < args.count { generateSynthetic = "pdf:" + args[i] }
            case "--synthetic-png":
                i += 1
                if i < args.count { generateSynthetic = "png:" + args[i] }
            case "--mode":
                i += 1
                if i < args.count {
                    switch args[i].lowercased() {
                    case "vector": config.mode = .vectorPDF
                    case "raster": config.mode = .raster
                    default: config.mode = .auto
                    }
                }
            case "--page":
                i += 1
                if i < args.count, let p = Int(args[i]) { config.pageIndex = p }
            case "--scale":
                i += 1
                if i < args.count, let s = Double(args[i]) { config.pdfRenderScale = CGFloat(s) }
            case "--min-cell":
                i += 1
                if i < args.count, let m = Double(args[i]) { config.minCellPixels = CGFloat(m) }
            case "--clusters":
                i += 1
                if i < args.count, let c = Int(args[i]) { config.maxSizeClusters = max(1, c) }
            case "--auto-page":
                if let url = inputURL {
                    config.pageIndex = SpaceDetectionEngine.findBestMapPage(url: url, config: config)
                }
            case "--overlay":
                i += 1
                if i < args.count { outOverlayURL = URL(fileURLWithPath: args[i]) }
            case "--export-db":
                i += 1
                if i < args.count { outDBURL = URL(fileURLWithPath: args[i]) }
            default:
                inputURL = URL(fileURLWithPath: args[i])
            }
            i += 1
        }

        if let syn = generateSynthetic {
            let parts = syn.split(separator: ":", maxSplits: 1).map(String.init)
            let url = URL(fileURLWithPath: parts[1])
            if parts[0] == "pdf" {
                try SyntheticMapGenerator.generatePDF(to: url)
            } else {
                try SyntheticMapGenerator.generatePNG(to: url)
            }
            inputURL = url
            print("Generated synthetic map at \(url.path)")
        }

        guard let inputURL else {
            print("Usage: detector-cli <map.pdf|map.png> [--mode auto|vector|raster] [--overlay out.png] [--export-db out.db]")
            print("       detector-cli --synthetic-pdf /tmp/test.pdf [--overlay out.png] [--export-db out.db]")
            return
        }

        guard let (result, image) = SpaceDetectionEngine.detect(url: inputURL, config: config) else {
            fputs("Failed to analyze \(inputURL.path)\n", stderr)
            exit(1)
        }

        print("=== Detection Result ===")
        print("Source: \(result.sourceName) (\(result.modeUsed.rawValue)) in \(String(format: "%.1f", result.elapsedMs)) ms")
        for line in result.diagnostics {
            print("  • \(line)")
        }
        let sampleCodes = result.cells.compactMap(\.displayCode).sorted().prefix(16)
        print("Sample codes: \(sampleCodes.joined(separator: ", "))")
        print("Text observations (\(result.textObservations.count)):")
        for obs in result.textObservations.prefix(40) {
            print(String(format: "  [%@] %@ @ (%.0f, %.0f, %.0fx%.0f)", obs.source.rawValue, obs.text, obs.rect.minX, obs.rect.minY, obs.rect.width, obs.rect.height))
        }

        if let outOverlayURL {
            try DebugRenderer.renderOverlay(image: image, result: result, to: outOverlayURL)
            print("Wrote overlay image: \(outOverlayURL.path)")
        }
        if let outDBURL {
            try AXiSExporter.exportSQLite(result: result, to: outDBURL)
            print("Wrote AXiS SQLite DB: \(outDBURL.path)")
        }
    }
}
