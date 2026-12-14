import SwiftUI

// MARK: - Export Sheet View

struct ExportSheetView: View {
    @Bindable var editor: EditorState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isInspectorPresentation) private var isInspector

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
                // Preview
                Section {
                    HStack {
                        Spacer()
                        if let exported = editor.exportedImage {
                            Image(uiImage: exported)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 200)
                        } else {
                            let preview = renderer.render(document: editor.document)
                            if let preview {
                                Image(uiImage: preview)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxHeight: 200)
                                }
                        }
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                // Export button
                Section {
                    Button {
                        Task { await doExport() }
                    } label: {
                        HStack {
                            Spacer()
                            if editor.isExporting {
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
                    .disabled(editor.isExporting)
                }

                // Format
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

                // Color Mode
                Section("Cuts.Export.ColorMode") {
                    Picker("Cuts.Export.ColorMode", selection: $editor.document.exportSettings.colorMode) {
                        ForEach(ExportColorMode.allCases) { mode in
                            Text(mode.localizedName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Resolution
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
    }

    private func doExport() async {
        guard let image = await editor.exportImage(renderer: renderer) else { return }
        let settings = editor.exportSettings
        let activityItems: [Any]
        if settings.format == .jpg {
            let data = image.jpegData(compressionQuality: settings.jpegQuality) ?? Data()
            activityItems = [data]
        } else {
            activityItems = [image]
        }
        await MainActor.run {
            let activityController = UIActivityViewController(
                activityItems: activityItems, applicationActivities: nil
            )
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let root = windowScene.windows.first?.rootViewController {
                var presenter = root
                while let presented = presenter.presentedViewController {
                    presenter = presented
                }
                activityController.popoverPresentationController?.sourceView = presenter.view
                presenter.present(activityController, animated: true)
            }
        }
    }
}
