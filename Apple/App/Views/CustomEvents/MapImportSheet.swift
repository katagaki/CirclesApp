import CoreGraphics
import SwiftUI
import UIKit

struct MapImportSheet: View {

    @Environment(\.dismiss) var dismiss
    @Environment(CustomEventStore.self) var customEvents

    let source: MapImportSource

    @State private var pages: [MapImportDraftPage] = []
    @State private var isAnalyzing: Bool = true
    @State private var analyzedCount: Int = 0
    @State private var totalCount: Int = 1
    @State private var errorMessage: String?

    @State private var selectedEventID: UUID?
    @State private var eventName: String = ""
    @State private var isSaving: Bool = false

    var includedPages: [MapImportDraftPage] {
        pages.filter(\.isIncluded)
    }

    var canImport: Bool {
        guard !isAnalyzing, !isSaving, !includedPages.isEmpty else { return false }
        if selectedEventID == nil {
            return !eventName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return true
    }

    var body: some View {
        NavigationStack {
            Group {
                if isAnalyzing {
                    analyzingView()
                } else if let errorMessage {
                    ContentUnavailableView(
                        "CustomEvents.Import.Failed",
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage)
                    )
                } else {
                    Form {
                        eventSection()
                        ForEach($pages) { $page in
                            MapImportPageRow(
                                page: $page,
                                showsIncludeToggle: pages.count > 1
                            )
                        }
                    }
                }
            }
            .navigationTitle("CustomEvents.Import.Title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Shared.Cancel", role: .cancel) {
                        dismiss()
                    }
                    .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("CustomEvents.Import.Action") {
                            Task { await performImport() }
                        }
                        .fontWeight(.semibold)
                        .disabled(!canImport)
                    }
                }
            }
        }
        .interactiveDismissDisabled(isSaving)
        .task {
            await analyzeSource()
        }
    }

    @ViewBuilder
    func analyzingView() -> some View {
        VStack(spacing: 16.0) {
            ProgressView(value: Double(analyzedCount), total: Double(max(totalCount, 1)))
                .frame(maxWidth: 240.0)
            Text("CustomEvents.Import.Analyzing.\(min(analyzedCount + 1, max(totalCount, 1))).\(max(totalCount, 1))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(32.0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    func eventSection() -> some View {
        Section("CustomEvents.Import.EventSection") {
            if !customEvents.events.isEmpty {
                Picker("CustomEvents.Import.Event", selection: $selectedEventID) {
                    Text("CustomEvents.Import.NewEvent").tag(UUID?.none)
                    ForEach(customEvents.events) { event in
                        Text(event.name).tag(UUID?.some(event.id))
                    }
                }
            }
            if selectedEventID == nil {
                LabeledContent("CustomEvents.Import.EventName") {
                    TextField("CustomEvents.Import.EventNamePlaceholder", text: $eventName)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
    }

    func analyzeSource() async {
        isAnalyzing = true
        errorMessage = nil

        switch source {
        case .file(let url):
            await analyzeFile(url)
        case .images(let dataList):
            await analyzeImages(dataList)
        }

        if pages.isEmpty && errorMessage == nil {
            errorMessage = String(localized: "CustomEvents.Import.CouldNotReadFile")
        }
        isAnalyzing = false
    }

    func analyzeFile(_ url: URL) async {
        let didStartAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let baseName = url.deletingPathExtension().lastPathComponent
        if eventName.isEmpty {
            eventName = baseName
        }

        let isPDF = url.pathExtension.lowercased() == "pdf"
        if isPDF {
            let pageCount = min(VectorPDFDetector.pageCount(url: url), 24)
            guard pageCount > 0 else {
                errorMessage = String(localized: "CustomEvents.Import.CouldNotReadFile")
                return
            }
            totalCount = pageCount
            analyzedCount = 0

            var drafts: [MapImportDraftPage] = []
            for idx in 0..<pageCount {
                let detected: (DetectionResult, CGImage)? = await Task.detached(priority: .userInitiated) {
                    var config = DetectionConfig()
                    config.pageIndex = idx
                    config.pdfRenderScale = 2.0
                    return SpaceDetectionEngine.detect(url: url, config: config)
                }.value
                analyzedCount = idx + 1

                if let (result, cgImage) = detected {
                    let thumb = Self.makeThumbnail(from: cgImage)
                    let defaultHall = pageCount == 1
                        ? String(localized: "CustomEvents.Import.DefaultHall")
                        : String(localized: "CustomEvents.Import.Page.\(idx + 1)")
                    drafts.append(
                        MapImportDraftPage(
                            pageNumber: idx + 1,
                            cgImage: cgImage,
                            thumbnail: thumb,
                            detection: result,
                            isIncluded: pageCount == 1 || !result.cells.isEmpty,
                            dayNumber: 1,
                            hallName: defaultHall,
                            supportsSubspaces: Self.guessSupportsSubspaces(result)
                        )
                    )
                }
            }
            if !drafts.isEmpty && drafts.allSatisfy({ !$0.isIncluded }) {
                drafts[0].isIncluded = true
            }
            pages = drafts
        } else {
            totalCount = 1
            analyzedCount = 0
            let detected: (DetectionResult, CGImage)? = await Task.detached(priority: .userInitiated) {
                SpaceDetectionEngine.detect(url: url, config: DetectionConfig())
            }.value
            analyzedCount = 1
            if let (result, cgImage) = detected {
                pages = [
                    MapImportDraftPage(
                        pageNumber: 1,
                        cgImage: cgImage,
                        thumbnail: Self.makeThumbnail(from: cgImage),
                        detection: result,
                        isIncluded: true,
                        dayNumber: 1,
                        hallName: String(localized: "CustomEvents.Import.DefaultHall"),
                        supportsSubspaces: Self.guessSupportsSubspaces(result)
                    )
                ]
            }
        }
    }

    func analyzeImages(_ dataList: [Data]) async {
        totalCount = max(dataList.count, 1)
        analyzedCount = 0

        var drafts: [MapImportDraftPage] = []
        for (idx, data) in dataList.enumerated() {
            let detected: (DetectionResult, CGImage)? = await Task.detached(priority: .userInitiated) {
                guard let uiImage = UIImage(data: data),
                      let cg = SpaceDetectionEngine.normalizedCGImage(from: uiImage) else {
                    return nil
                }
                return SpaceDetectionEngine.detect(
                    cgImage: cg,
                    sourceName: "Photo \(idx + 1)",
                    config: DetectionConfig()
                )
            }.value
            analyzedCount = idx + 1

            if let (result, cgImage) = detected {
                let defaultHall = dataList.count == 1
                    ? String(localized: "CustomEvents.Import.DefaultHall")
                    : String(localized: "CustomEvents.MapNumber.\(idx + 1)")
                drafts.append(
                    MapImportDraftPage(
                        pageNumber: idx + 1,
                        cgImage: cgImage,
                        thumbnail: Self.makeThumbnail(from: cgImage),
                        detection: result,
                        isIncluded: true,
                        dayNumber: 1,
                        hallName: defaultHall,
                        supportsSubspaces: Self.guessSupportsSubspaces(result)
                    )
                )
            }
        }
        pages = drafts
    }

    func performImport() async {
        isSaving = true
        let importPages = includedPages.map { page in
            CustomEventStore.ImportedMapPage(
                cgImage: page.cgImage,
                detection: page.detection,
                dayID: page.dayNumber,
                dayLabel: String(localized: "Shared.\(page.dayNumber)th.Day"),
                hallName: page.hallName,
                supportsSubspaces: page.supportsSubspaces
            )
        }
        if let imported = await customEvents.importMaps(
            eventID: selectedEventID,
            eventName: eventName,
            pages: importPages
        ) {
            UserDefaults.standard.set(imported.firstMap.id, forKey: selectedMapKey)
            UserDefaults.standard.set(imported.firstMap.dayID, forKey: selectedDateKey)
            dismiss()
        } else {
            isSaving = false
        }
    }

    private static func guessSupportsSubspaces(_ result: DetectionResult) -> Bool {
        // Events like Bunfuri have large cell counts with 3-digit numbers and no a/b split;
        // COMITIA-style maps default to a/b split when spaces are <= 60 per block.
        let maxNum = result.cells.compactMap(\.spaceNumber).max() ?? 0
        return maxNum <= 60
    }

    private static func makeThumbnail(from cgImage: CGImage) -> UIImage {
        let maxDim: CGFloat = 180.0
        let w = CGFloat(cgImage.width)
        let h = CGFloat(cgImage.height)
        let scale = min(1.0, maxDim / max(w, h, 1.0))
        let size = CGSize(width: max(1, (w * scale).rounded()), height: max(1, (h * scale).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIImage(cgImage: cgImage).draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
