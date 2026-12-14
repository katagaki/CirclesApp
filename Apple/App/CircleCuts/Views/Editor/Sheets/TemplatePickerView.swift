import SwiftUI

// MARK: - Template Picker View

struct TemplatePickerView: View {
    var editor: EditorState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isInspectorPresentation) private var isInspector

    @State private var editingTemplate: CircleCutTemplate

    init(editor: EditorState) {
        self.editor = editor
        _editingTemplate = State(initialValue: editor.document.template)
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
                // Predefined templates
                Section("Cuts.Template.PredefinedTemplates") {
                    ForEach(CircleCutTemplate.predefined) { tmpl in
                        templateRow(tmpl)
                    }
                    templateRow(.custom)
                }

                // Canvas Size
                Section("Cuts.Template.CanvasSize") {
                    HStack {
                        Text("Cuts.Common.Width")
                        Spacer()
                        TextField(
                            "Cuts.Common.Width",
                            value: $editingTemplate.canvasSize.width,
                            format: FloatingPointFormatStyle<CGFloat>()
                        )
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("Cuts.Common.Px")
                    }
                    HStack {
                        Text("Cuts.Common.Height")
                        Spacer()
                        TextField(
                            "Cuts.Common.Height",
                            value: $editingTemplate.canvasSize.height,
                            format: FloatingPointFormatStyle<CGFloat>()
                        )
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("Cuts.Common.Px")
                    }
                }

                // Border
                Section("Cuts.Template.Border") {
                    HStack {
                        Text("Cuts.Template.Outer")
                        Spacer()
                        TextField(
                            "Cuts.Template.Outer",
                            value: $editingTemplate.outerBorderThickness,
                            format: FloatingPointFormatStyle<CGFloat>()
                        )
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("Cuts.Common.Px")
                    }
                    ColorPickerRow(
                        title: String(localized: "Cuts.Common.Color"),
                        color: $editingTemplate.outerBorderColor
                    )
                    HStack {
                        Text("Cuts.Template.Inner")
                        Spacer()
                        TextField(
                            "Cuts.Template.Inner",
                            value: $editingTemplate.innerBorderThickness,
                            format: FloatingPointFormatStyle<CGFloat>()
                        )
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("Cuts.Common.Px")
                    }
                    ColorPickerRow(
                        title: String(localized: "Cuts.Common.Color"),
                        color: $editingTemplate.innerBorderColor
                    )
                }

                // Text Area
                Section("Cuts.Template.TextArea") {
                    Toggle("Cuts.Template.EnableTextArea", isOn: $editingTemplate.textAreaEnabled)
                    if editingTemplate.textAreaEnabled {
                        Picker("Cuts.Common.Position", selection: $editingTemplate.textAreaPosition) {
                            ForEach(TextAreaPosition.allCases, id: \.self) { pos in
                                Text(pos.localizedName).tag(pos)
                            }
                        }
                        HStack {
                            Text("Cuts.Common.Height")
                            Spacer()
                            TextField(
                                "Cuts.Common.Height",
                                value: $editingTemplate.textAreaHeight,
                                format: FloatingPointFormatStyle<CGFloat>()
                            )
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                            Text("Cuts.Common.Px")
                        }
                        Toggle("Cuts.Template.TransparentBackground", isOn: $editingTemplate.textAreaTransparent)
                    }
                }

                // Checkbox Area
                Section("Cuts.Template.CheckboxArea") {
                    Toggle("Cuts.Template.EnableCheckboxArea", isOn: $editingTemplate.checkboxAreaEnabled)
                    if editingTemplate.checkboxAreaEnabled {
                        HStack {
                            Text("Cuts.Common.Width")
                            Spacer()
                            TextField(
                                "Cuts.Common.Width",
                                value: $editingTemplate.checkboxAreaSize.width,
                                format: FloatingPointFormatStyle<CGFloat>()
                            )
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                            Text("Cuts.Common.Px")
                        }
                        HStack {
                            Text("Cuts.Common.Height")
                            Spacer()
                            TextField(
                                "Cuts.Common.Height",
                                value: $editingTemplate.checkboxAreaSize.height,
                                format: FloatingPointFormatStyle<CGFloat>()
                            )
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                            Text("Cuts.Common.Px")
                        }
                    }
                }

                // Header Font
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
