import SwiftUI

struct ExportSheetView: View {
    @Bindable var editor: EditorState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isInspectorPresentation) private var isInspector

    @State private var previewImage: UIImage?
    @State private var lastRenderedSettings: ExportSettings?
    @State private var isExporting: Bool = false
    @State private var isExportFailedAlertShowing: Bool = false

    private let renderer = CircleCutRenderer()

    var body: some View {
        NavigationStack {
            exportContent
                .toolbarRole(.navigationStack)
                .navigationBarBackButtonHidden(isInspector)
        }
    }

    private var exportContent: some View {
        Form {
            Section {
                HStack {
                    Spacer()
                    if let previewImage {
                        Image(uiImage: previewImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                    } else {
                        ProgressView()
                            .frame(height: 200)
                    }
                    Spacer()
                }
                .listRowBackground(Color.clear)
            }

            Section {
                Button {
                    Task { await doExport() }
                } label: {
                    HStack {
                        Spacer()
                        if isExporting {
                            ProgressView()
                                .padding(.trailing, 8)
                            Text("Cuts.Export.Rendering")
                        } else {
                            Label("Cuts.Export.Export", systemImage: "square.and.arrow.up")
                                .fontWeight(.semibold)
                        }
                        Spacer()
                    }
                }
                .disabled(isExporting)
            }

            Section("Cuts.Export.Format") {
                Picker("Cuts.Export.FileFormat", selection: $editor.document.exportSettings.format) {
                    ForEach(ExportFormat.allCases) { format in
                        Text(format.localizedName).tag(format)
                    }
                }
                .pickerStyle(.segmented)

                if editor.document.exportSettings.format == .jpg {
                    HStack {
                        Text("Cuts.Export.JpegQuality")
                        Spacer()
                        Text("\(Int(editor.document.exportSettings.jpegQuality * 100))%")
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $editor.document.exportSettings.jpegQuality, in: 0.1...1.0, step: 0.05)
                }
            }

            Section("Cuts.Export.ColorMode") {
                Picker("Cuts.Export.ColorMode", selection: $editor.document.exportSettings.colorMode) {
                    ForEach(ExportColorMode.allCases) { mode in
                        Text(mode.localizedName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Cuts.Export.Resolution") {
                Picker("Cuts.Export.Resolution", selection: $editor.document.exportSettings.resolution) {
                    ForEach(ExportResolution.allCases) { res in
                        Text(res.label).tag(res)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
        }
        .listSectionSpacing(.compact)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(String(localized: "Cuts.Toolbar.Export"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .close) { dismiss() }
            }
        }
        .alert("Cuts.Export.Failed.Title", isPresented: $isExportFailedAlertShowing) {
            Button("Shared.OK", role: .cancel) {}
        } message: {
            Text("Cuts.Export.Failed.Message")
        }
        .task(id: editor.documentRevision) {
            let settings = editor.document.exportSettings
            if let last = lastRenderedSettings,
               previewImage != nil,
               last.colorMode == settings.colorMode,
               (last.format != settings.format
                || last.jpegQuality != settings.jpegQuality
                || last.resolution != settings.resolution) {
                lastRenderedSettings = settings
                return
            }
            lastRenderedSettings = settings
            let document = editor.document
            let renderer = self.renderer
            previewImage = await Task.detached(priority: .userInitiated) {
                renderer.renderPreview(document: document)
            }.value
        }
    }

    private func doExport() async {
        isExporting = true
        defer { isExporting = false }

        let document = editor.document
        let renderer = self.renderer
        let data = await Task.detached(priority: .userInitiated) {
            renderer.exportData(for: document)
        }.value
        guard let data else {
            isExportFailedAlertShowing = true
            return
        }

        let rawName = document.circleName.trimmingCharacters(in: .whitespacesAndNewlines)
        let sanitized = rawName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let baseName = sanitized.isEmpty ? "CircleCut" : sanitized
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(baseName).\(document.exportSettings.format.fileExtension)")
        do {
            try data.write(to: fileURL, options: .atomic)
        } catch {
            isExportFailedAlertShowing = true
            return
        }

        let activityController = UIActivityViewController(
            activityItems: [fileURL], applicationActivities: nil
        )
        if let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive && $0.keyWindow != nil }),
           let root = windowScene.keyWindow?.rootViewController {
            var presenter = root
            while let presented = presenter.presentedViewController {
                presenter = presented
            }
            activityController.popoverPresentationController?.sourceView = presenter.view
            let bounds = presenter.view.bounds
            activityController.popoverPresentationController?.sourceRect = CGRect(
                x: bounds.midX, y: bounds.midY, width: 1, height: 1
            )
            presenter.present(activityController, animated: true)
        }
    }
}
