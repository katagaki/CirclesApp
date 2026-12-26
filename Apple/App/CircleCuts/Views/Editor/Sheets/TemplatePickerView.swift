import SwiftUI

struct TemplatePickerView: View {
    var editor: EditorState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isInspectorPresentation) private var isInspector

    @State private var editingTemplate: CircleCutTemplate
    @State private var originalTemplate: CircleCutTemplate

    init(editor: EditorState) {
        self.editor = editor
        _editingTemplate = State(initialValue: editor.document.template)
        _originalTemplate = State(initialValue: editor.document.template)
    }

    var body: some View {
        if isInspector {
            templateContent
                .onChange(of: editingTemplate) { _, newValue in
                    editor.document.template = newValue
                }
        } else {
            NavigationStack {
                templateContent
                    .toolbarRole(.navigationStack)
            }
        }
    }

    private var templateContent: some View {
        Form {
                Section("Cuts.Template.PredefinedTemplates") {
                    ForEach(CircleCutTemplate.predefined) { tmpl in
                        templateRow(tmpl)
                    }
                    templateRow(.custom)
                }

                Section("Cuts.Template.CanvasSize") {
                    PixelFieldRow(title: "Cuts.Common.Width", value: $editingTemplate.canvasSize.width)
                    PixelFieldRow(title: "Cuts.Common.Height", value: $editingTemplate.canvasSize.height)
                }

                Section("Cuts.Template.Border") {
                    PixelFieldRow(title: "Cuts.Template.Outer", value: $editingTemplate.outerBorderThickness)
                    ColorPickerRow(
                        title: String(localized: "Cuts.Common.Color"),
                        color: $editingTemplate.outerBorderColor
                    )
                    PixelFieldRow(title: "Cuts.Template.Inner", value: $editingTemplate.innerBorderThickness)
                    ColorPickerRow(
                        title: String(localized: "Cuts.Common.Color"),
                        color: $editingTemplate.innerBorderColor
                    )
                }

                Section("Cuts.Template.TextArea") {
                    Toggle("Cuts.Template.EnableTextArea", isOn: $editingTemplate.textAreaEnabled)
                    if editingTemplate.textAreaEnabled {
                        Picker("Cuts.Common.Position", selection: $editingTemplate.textAreaPosition) {
                            ForEach(TextAreaPosition.allCases, id: \.self) { pos in
                                Text(pos.localizedName).tag(pos)
                            }
                        }
                        PixelFieldRow(title: "Cuts.Common.Height", value: $editingTemplate.textAreaHeight)
                        Toggle("Cuts.Template.TransparentBackground", isOn: $editingTemplate.textAreaTransparent)
                    }
                }

                Section("Cuts.Template.CheckboxArea") {
                    Toggle("Cuts.Template.EnableCheckboxArea", isOn: $editingTemplate.checkboxAreaEnabled)
                    if editingTemplate.checkboxAreaEnabled {
                        PixelFieldRow(title: "Cuts.Common.Width", value: $editingTemplate.checkboxAreaSize.width)
                        PixelFieldRow(title: "Cuts.Common.Height", value: $editingTemplate.checkboxAreaSize.height)
                    }
                }

                Section("Cuts.Template.HeaderFont") {
                    FontPickerRow(
                        selectedFontName: $editingTemplate.headerFontName,
                        label: String(localized: "Cuts.Common.Font")
                    )
                }
            }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(String(localized: "Cuts.Toolbar.Template"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .cancel) {
                    editor.document.template = originalTemplate
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(role: .confirm) {
                    editor.document.template = editingTemplate
                    dismiss()
                }
            }
        }
    }

    private func templateRow(_ tmpl: CircleCutTemplate) -> some View {
        Button {
            editingTemplate = tmpl
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tmpl.localizedDisplayName)
                        .foregroundColor(.primary)
                    Text("\(Int(tmpl.canvasSize.width))×\(Int(tmpl.canvasSize.height))px")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if editingTemplate.name == tmpl.name {
                    Image(systemName: "checkmark")
                        .foregroundColor(.accentColor)
                }
            }
        }
    }
}
