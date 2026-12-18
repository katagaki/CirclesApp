import SwiftUI

struct EditorView: View {
    @Bindable var editor: EditorState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var sheetDetent: PresentationDetent = .height(300)
    @State private var exportSheetDetent: PresentationDetent = .large
    @State private var zoomResetToken: Int = 0
    @Namespace private var transitionNamespace

    private var useInspector: Bool { horizontalSizeClass == .regular }

    private var panelPresented: Binding<Bool> {
        Binding(
            get: { editor.panel != nil && !(useInspector && editor.panel == .layers) },
            set: { if !$0 { editor.panel = nil } }
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            if useInspector {
                LayerManagerView(editor: editor)
                    .frame(width: 320)
                    .environment(\.isInspectorPresentation, true)
                Divider()
            }
            mainEditor
        }
    }

    @ViewBuilder
    private var mainEditor: some View {
        canvasPreview
            .ignoresSafeArea()
            .ignoresSafeArea(.keyboard)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                ToolbarPanelView(editor: editor, transitionNamespace: transitionNamespace)
            }
            .onChange(of: editor.panel) {
                sheetDetent = .height(300)
            }
            .onChange(of: editor.document.template.canvasSize) {
                zoomResetToken += 1
            }
            .adaptiveSheet(isPresented: panelPresented, useInspector: useInspector) {
                switch editor.panel {
                case .template:
                    TemplatePickerView(editor: editor)
                        .presentationDetents([.large])
                        .presentationContentInteraction(.scrolls)
                case .settings:
                    ProjectSettingsView(editor: editor)
                        .presentationDetents([.height(300), .large], selection: $sheetDetent)
                        .presentationBackgroundInteraction(.enabled)
                        .presentationContentInteraction(.scrolls)
                        .interactiveDismissDisabled()
                case .export:
                    ExportSheetView(editor: editor)
                        .presentationDetents([.medium, .large], selection: $exportSheetDetent)
                        .presentationContentInteraction(.scrolls)
                case .layers:
                    LayerManagerView(editor: editor)
                        .presentationDetents([.height(300), .large], selection: $sheetDetent)
                        .presentationBackgroundInteraction(.enabled)
                        .presentationContentInteraction(.scrolls)
                        .interactiveDismissDisabled()
                        .navigationTransition(.zoom(sourceID: "layerManager", in: transitionNamespace))
                case .selection:
                    SelectedElementInspectorView(editor: editor)
                        .presentationDetents([.height(100), .height(300), .large], selection: $sheetDetent)
                        .presentationBackgroundInteraction(.enabled)
                        .presentationContentInteraction(.scrolls)
                        .interactiveDismissDisabled()
                case nil:
                    EmptyView()
                }
            }
            .fullScreenCover(isPresented: $editor.showSquiggleEditor) {
                SquiggleEditorView(editor: editor)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editor.panel = .export
                    } label: {
                        Label(String(localized: "Cuts.Toolbar.Export"), systemImage: "square.and.arrow.up")
                    }
                }
                if useInspector {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            editor.toggle(.template)
                        } label: {
                            Label(String(localized: "Cuts.Toolbar.Template"), systemImage: "rectangle.on.rectangle")
                        }
                        .tint(editor.panel == .template ? .accentColor : nil)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            editor.toggle(.settings)
                        } label: {
                            Label(String(localized: "Cuts.Toolbar.Document"), systemImage: "doc.badge.gearshape")
                        }
                        .tint(editor.panel == .settings ? .accentColor : nil)
                    }
                }
                if !useInspector {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button {
                                editor.toggle(.template)
                            } label: {
                                Label(String(localized: "Cuts.More.Template"), systemImage: "rectangle.on.rectangle")
                            }
                            Button {
                                editor.toggle(.settings)
                            } label: {
                                Label(String(localized: "Cuts.More.DocumentSettings"), systemImage: "doc.badge.gearshape")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                        }
                    }
                }
            }
    }

    @ViewBuilder
    private var canvasPreview: some View {
        let template = editor.document.template

        ZStack {
            Color(UIColor.secondarySystemBackground)

            CutZoomableScrollView(additionalBottomInset: 60,
                               focalSize: template.canvasSize,
                               zoomResetToken: zoomResetToken) {
                Color.clear
                    .frame(width: template.canvasSize.width * 3,
                           height: template.canvasSize.height * 3)
                    .overlay {
                        EditorCanvasView(editor: editor)
                            .frame(width: template.canvasSize.width,
                                   height: template.canvasSize.height)
                            .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)
                    }
                    .padding(16)
            }
        }
    }
}

private struct InspectorPresentationKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var isInspectorPresentation: Bool {
        get { self[InspectorPresentationKey.self] }
        set { self[InspectorPresentationKey.self] = newValue }
    }
}

private extension View {
    @ViewBuilder
    func adaptiveSheet<Content: View>(
        isPresented: Binding<Bool>,
        useInspector: Bool,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        if useInspector {
            self.inspector(isPresented: isPresented) {
                content()
                    .environment(\.isInspectorPresentation, true)
                    .inspectorColumnWidth(min: 320, ideal: 380, max: 480)
            }
        } else {
            self.sheet(isPresented: isPresented) {
                content()
            }
        }
    }
}
