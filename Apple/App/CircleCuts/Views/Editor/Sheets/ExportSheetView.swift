import SwiftUI

struct ExportSheetView: View {
    @Bindable var editor: EditorState
    @Environment(CutLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isInspectorPresentation) private var isInspector

    @State private var previewImage: UIImage?
    @State private var lastRenderedSettings: ExportSettings?
    @State private var isExporting: Bool = false
    @State private var isExportFailedAlertShowing: Bool = false
    @State private var isExportingCutFile: Bool = false
    @State private var cutFileFailure: CutFailure?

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

            Section {
                Button {
                    Task { await exportCutFile() }
                } label: {
                    HStack {
                        Label("Cuts.Export.CutFile", systemImage: "square.3.layers.3d")
                        Spacer()
                        if isExportingCutFile {
                            ProgressView()
                        }
                    }
                }
                .disabled(isExportingCutFile)
            } footer: {
                Text("Cuts.Export.CutFile.Footer")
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
        .cutFailureAlert($cutFileFailure)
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

        let baseName = CutPackageCoder.exportFilename(for: document.circleName)
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(baseName).\(document.exportSettings.format.fileExtension)")
        do {
            try data.write(to: fileURL, options: .atomic)
        } catch {
            isExportFailedAlertShowing = true
            return
        }

        CutShareSheet.present(fileURL)
    }

    private func exportCutFile() async {
        isExportingCutFile = true
        defer { isExportingCutFile = false }
        do {
            try await library.save(editor.document)
            CutShareSheet.present(try await library.exportPackage(id: editor.document.id))
        } catch {
            cutFileFailure = CutFailure(.export, error: error)
        }
    }
}
