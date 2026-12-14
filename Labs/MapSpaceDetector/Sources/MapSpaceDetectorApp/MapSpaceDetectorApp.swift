import AppKit
import DetectorCore
import SwiftUI
import UniformTypeIdentifiers

@main
struct MapSpaceDetectorApp: App {
    var body: some Scene {
        WindowGroup("Map Space Detector PoC") {
            ContentView()
                .frame(minWidth: 1120, minHeight: 720)
        }
    }
}

@MainActor
@Observable
final class DetectorViewModel {
    var config = DetectionConfig()
    var sourceURL: URL?
    var renderedImage: NSImage?
    var result: DetectionResult?
    var selectedCellID: Int?
    var isRunning = false
    var statusMessage = "Drop a PDF / PNG map or load the synthetic COMITIA sample."

    var showCells = true
    var showIslands = true
    var showLabels = true
    var showOCRBoxes = true
    var zoom: CGFloat = 1.0

    func loadSynthetic(asPDF: Bool) {
        let dir = FileManager.default.temporaryDirectory
        let url = dir.appendingPathComponent(asPDF ? "synthetic-comitia.pdf" : "synthetic-comitia.png")
        do {
            if asPDF {
                try SyntheticMapGenerator.generatePDF(to: url)
            } else {
                try SyntheticMapGenerator.generatePNG(to: url)
            }
            load(url: url)
        } catch {
            statusMessage = "Failed to generate synthetic map: \(error.localizedDescription)"
        }
    }

    func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf, .png, .jpeg, .tiff]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            load(url: url)
        }
    }

    func load(url: URL) {
        sourceURL = url
        if url.pathExtension.lowercased() == "pdf" && VectorPDFDetector.pageCount(url: url) > 1 {
            config.pageIndex = SpaceDetectionEngine.findBestMapPage(url: url, config: config)
        } else {
            config.pageIndex = 0
        }
        runDetection()
    }

    func renameSelectedIsland(to newBlock: String) {
        guard var res = result, let cell = selectedCell else { return }
        let islandID = cell.islandID
        let trimmed = newBlock.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let idx = res.islands.firstIndex(where: { $0.id == islandID }) {
            res.islands[idx].blockName = trimmed
            res.islands[idx].confidence = .verified
        }
        for i in res.cells.indices where res.cells[i].islandID == islandID {
            res.cells[i].blockName = trimmed
            res.cells[i].confidence = .verified
        }
        result = res
    }

    func flipSelectedIslandNumbering() {
        guard var res = result, let cell = selectedCell else { return }
        let islandID = cell.islandID
        let indices = res.cells.indices.filter { res.cells[$0].islandID == islandID }
        let nums = indices.compactMap { res.cells[$0].spaceNumber }
        guard let minN = nums.min(), let maxN = nums.max() else { return }
        for i in indices {
            if let n = res.cells[i].spaceNumber {
                res.cells[i].spaceNumber = minN + maxN - n
                res.cells[i].confidence = .verified
            }
        }
        result = res
    }

    func deleteSelectedIsland() {
        guard var res = result, let cell = selectedCell else { return }
        let islandID = cell.islandID
        res.cells.removeAll { $0.islandID == islandID }
        res.islands.removeAll { $0.id == islandID }
        selectedCellID = nil
        result = res
    }

    func runDetection() {
        guard let url = sourceURL else { return }
        let currentConfig = config
        isRunning = true
        statusMessage = "Analyzing \(url.lastPathComponent)…"

        Task.detached(priority: .userInitiated) {
            let output = SpaceDetectionEngine.detect(url: url, config: currentConfig)
            await MainActor.run {
                self.isRunning = false
                guard let (res, cgImage) = output else {
                    self.statusMessage = "Could not load or analyze \(url.lastPathComponent)."
                    return
                }
                self.result = res
                self.renderedImage = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
                self.selectedCellID = nil
                self.statusMessage = String(
                    format: "%@ (%@) — %d spaces in %d islands (%.0f ms)",
                    res.sourceName, res.modeUsed.rawValue, res.cells.count, res.islands.count, res.elapsedMs
                )
            }
        }
    }

    func exportSQLite() {
        guard let result else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "imported-map.db"
        panel.allowedContentTypes = [.database]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try AXiSExporter.exportSQLite(result: result, to: url)
                statusMessage = "Exported AXiS SQLite DB to \(url.lastPathComponent)"
            } catch {
                statusMessage = "Export failed: \(error.localizedDescription)"
            }
        }
    }

    var selectedCell: DetectedCell? {
        guard let id = selectedCellID, let result else { return nil }
        return result.cells.first { $0.id == id }
    }
}

struct ContentView: View {
    @State private var vm = DetectorViewModel()

    var body: some View {
        NavigationSplitView {
            SidebarView(vm: vm)
                .navigationSplitViewColumnWidth(min: 280, ideal: 310, max: 360)
        } detail: {
            VStack(spacing: 0) {
                toolbar
                Divider()
                MapCanvasView(vm: vm)
                    .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                        guard let provider = providers.first else { return false }
                        _ = provider.loadObject(ofClass: URL.self) { url, _ in
                            guard let url else { return }
                            Task { @MainActor in vm.load(url: url) }
                        }
                        return true
                    }
                Divider()
                HStack {
                    if vm.isRunning {
                        ProgressView().controlSize(.small)
                    }
                    Text(vm.statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let res = vm.result {
                        Text("Modal cell: \(Int(res.modalCellSize.width))×\(Int(res.modalCellSize.height)) px")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
        }
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Button("Open Map…") { vm.openFilePicker() }
            Button("Synthetic PDF") { vm.loadSynthetic(asPDF: true) }
            Button("Synthetic PNG") { vm.loadSynthetic(asPDF: false) }
            Divider().frame(height: 18)
            Button("Re-run") { vm.runDetection() }
                .disabled(vm.sourceURL == nil || vm.isRunning)
            Button("Export AXiS DB…") { vm.exportSQLite() }
                .disabled(vm.result == nil)
            Spacer()
            HStack(spacing: 6) {
                Text("Zoom")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Slider(value: $vm.zoom, in: 0.25...3.0)
                    .frame(width: 110)
                Text("\(Int(vm.zoom * 100))%")
                    .font(.caption.monospacedDigit())
                    .frame(width: 38, alignment: .trailing)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

struct SidebarView: View {
    @Bindable var vm: DetectorViewModel

    var body: some View {
        Form {
            Section("Detection") {
                Picker("Mode", selection: $vm.config.mode) {
                    ForEach(DetectionMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                Picker("a/b Rule", selection: $vm.config.abConvention) {
                    ForEach(ABConvention.allCases) { conv in
                        Text(conv.rawValue).tag(conv)
                    }
                }
                Toggle("Vision OCR fallback", isOn: $vm.config.useVisionOCR)
                Toggle("Chain collinear islands", isOn: $vm.config.chainCollinearIslands)
                Stepper("Size clusters: \(vm.config.maxSizeClusters)", value: $vm.config.maxSizeClusters, in: 1...3)
                if let res = vm.result, res.pageCount > 1 {
                    Stepper(
                        "PDF page: \(vm.config.pageIndex + 1) / \(res.pageCount)",
                        value: $vm.config.pageIndex,
                        in: 0...(res.pageCount - 1)
                    )
                    .onChange(of: vm.config.pageIndex) { _, _ in vm.runDetection() }
                }
                LabeledContent("Dark threshold: \(vm.config.darkThreshold)") {
                    Slider(
                        value: Binding(
                            get: { Double(vm.config.darkThreshold) },
                            set: { vm.config.darkThreshold = Int($0) }
                        ),
                        in: 60...220
                    )
                }
                LabeledContent("Min cell: \(Int(vm.config.minCellPixels)) px") {
                    Slider(value: $vm.config.minCellPixels, in: 6...40)
                }
                LabeledContent("Max cell: \(Int(vm.config.maxCellPixels)) px") {
                    Slider(value: $vm.config.maxCellPixels, in: 40...220)
                }
            }

            Section("Overlays") {
                Toggle("Detected cells", isOn: $vm.showCells)
                Toggle("Island bounds", isOn: $vm.showIslands)
                Toggle("Space codes & a/b", isOn: $vm.showLabels)
                Toggle("PDF / OCR text boxes", isOn: $vm.showOCRBoxes)
            }

            if let cell = vm.selectedCell {
                Section("Selected Space") {
                    LabeledContent("Code", value: cell.displayCode ?? "—")
                    LabeledContent("Island", value: "#\(cell.islandID)")
                    LabeledContent("Layout", value: "\(cell.layout.label) (\(cell.layout.rawValue))")
                    LabeledContent("Confidence", value: cell.confidence.rawValue)
                    LabeledContent(
                        "Rect",
                        value: "\(Int(cell.rect.minX)), \(Int(cell.rect.minY)) (\(Int(cell.rect.width))×\(Int(cell.rect.height)))"
                    )
                    HStack {
                        Button("Flip 01↔N") { vm.flipSelectedIslandNumbering() }
                        Button("Delete Island", role: .destructive) { vm.deleteSelectedIsland() }
                    }
                    .controlSize(.small)
                }
            }

            if let res = vm.result {
                Section("Diagnostics") {
                    ForEach(res.diagnostics, id: \.self) { line in
                        Text(line)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct MapCanvasView: View {
    var vm: DetectorViewModel

    var body: some View {
        if let nsImage = vm.renderedImage, let result = vm.result {
            ScrollView([.horizontal, .vertical]) {
                let w = CGFloat(result.imageWidth) * vm.zoom
                let h = CGFloat(result.imageHeight) * vm.zoom

                ZStack(alignment: .topLeading) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .frame(width: w, height: h)

                    Canvas { context, _ in
                        let z = vm.zoom
                        if vm.showIslands {
                            for island in result.islands {
                                let r = scale(island.bounds, by: z).insetBy(dx: -2, dy: -2)
                                context.stroke(Path(r), with: .color(.blue.opacity(0.75)), lineWidth: 2)
                            }
                        }

                        if vm.showCells {
                            for cell in result.cells {
                                let r = scale(cell.rect, by: z)
                                let isSelected = cell.id == vm.selectedCellID
                                let color: Color = switch cell.confidence {
                                case .verified: .green
                                case .inferred: .orange
                                case .unnumbered: .red
                                }
                                context.fill(Path(r), with: .color(color.opacity(isSelected ? 0.55 : 0.25)))
                                context.stroke(
                                    Path(r),
                                    with: .color(isSelected ? .white : color.opacity(0.9)),
                                    lineWidth: isSelected ? 2.5 : 1.0
                                )
                                if vm.showLabels, let code = cell.displayCode {
                                    let label = Text("\(code)\n\(cell.layout.label)")
                                        .font(.system(size: max(8, 10 * z), weight: .bold, design: .monospaced))
                                        .foregroundColor(.primary)
                                    context.draw(label, at: CGPoint(x: r.midX, y: r.midY))
                                }
                            }
                        }

                        if vm.showOCRBoxes {
                            for obs in result.textObservations {
                                let r = scale(obs.rect, by: z)
                                context.stroke(Path(r), with: .color(.purple.opacity(0.75)), lineWidth: 1)
                            }
                        }
                    }
                    .frame(width: w, height: h)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        let pt = CGPoint(x: location.x / vm.zoom, y: location.y / vm.zoom)
                        vm.selectedCellID = result.cells.first { $0.rect.contains(pt) }?.id
                    }
                }
                .frame(width: w, height: h)
                .padding(24)
            }
            .background(Color(nsColor: .underPageBackgroundColor))
        } else {
            VStack(spacing: 12) {
                Image(systemName: "map")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
                Text("Drop a COMITIA / event floor map (PDF or PNG) here")
                    .font(.headline)
                HStack {
                    Button("Open Map…") { vm.openFilePicker() }
                    Button("Load Synthetic COMITIA PDF") { vm.loadSynthetic(asPDF: true) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func scale(_ rect: CGRect, by z: CGFloat) -> CGRect {
        CGRect(x: rect.minX * z, y: rect.minY * z, width: rect.width * z, height: rect.height * z)
    }
}
