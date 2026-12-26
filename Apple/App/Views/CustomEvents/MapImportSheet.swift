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
        guard !isAnalyzing, !isSaving, !includedPages.isEmpty,
              !pages.contains(where: \.isDetecting) else { return false }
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
                    Button(role: .cancel) {
                        dismiss()
                    }
                    .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button(role: .confirm) {
                            Task { await performImport() }
                        }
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
            await analyze(dataList.map { .photo($0) }) { "CustomEvents.MapNumber.\($0)" }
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
        let pageCount = isPDF ? min(VectorPDFDetector.pageCount(url: url), 24) : 1
        await analyze((0..<pageCount).map { .file(url, pageIndex: $0) }) { "CustomEvents.Import.Page.\($0)" }
    }

    func analyze(
        _ sources: [MapDetector.Source], hallName: (Int) -> String.LocalizationValue
    ) async {
        totalCount = max(sources.count, 1)
        analyzedCount = 0

        var drafts: [MapImportDraftPage] = []
        for (index, source) in sources.enumerated() {
            let reading = await MapImportDraftPage.Reading.detect(source)
            analyzedCount = index + 1
            guard let reading else { continue }
            let number = index + 1
            drafts.append(
                MapImportDraftPage(
                    pageNumber: number,
                    source: source,
                    reading: reading,
                    isIncluded: sources.count == 1 || reading.looksLikeMap,
                    hallName: sources.count == 1
                        ? String(localized: "CustomEvents.Import.DefaultHall")
                        : String(localized: hallName(number))
                )
            )
        }
        if !drafts.isEmpty && drafts.allSatisfy({ !$0.isIncluded }) {
            drafts[0].isIncluded = true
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
}
