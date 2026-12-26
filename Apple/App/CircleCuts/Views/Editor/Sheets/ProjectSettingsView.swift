import SwiftUI

struct ProjectSettingsView: View {
    @Bindable var editor: EditorState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isInspectorPresentation) private var isInspector

    var body: some View {
        if isInspector {
            settingsContent
        } else {
            NavigationStack {
                settingsContent
                    .toolbarRole(.navigationStack)
            }
        }
    }

    private var settingsContent: some View {
        Form {
                Section(String(localized: "Cuts.Document.CircleInfo")) {
                    TextField(String(localized: "Cuts.Document.CircleName"), text: $editor.document.circleName)
                        .autocorrectionDisabled()
                    TextField(String(localized: "Cuts.SpaceNumber.Placeholder"), text: $editor.document.spaceNumber.text)
                        .autocorrectionDisabled()
                }

                Section(String(localized: "Cuts.SpaceNumber.Style")) {
                    Picker(String(localized: "Cuts.Common.Position"), selection: $editor.document.spaceNumber.position) {
                        ForEach(SpaceNumberPosition.allCases, id: \.self) { pos in
                            Text(pos.localizedName).tag(pos)
                        }
                    }
                    FontPickerRow(
                        selectedFontName: $editor.document.spaceNumber.fontName,
                        label: String(localized: "Cuts.Common.Font")
                    )
                    HStack {
                        Text("Cuts.Common.Size")
                        Spacer()
                        Stepper(
                            "\(Int(editor.document.spaceNumber.fontSize)) pt",
                            value: $editor.document.spaceNumber.fontSize,
                            in: 6...72, step: 1
                        )
                    }
                    ColorPickerRow(title: String(localized: "Cuts.Common.Color"), color: $editor.document.spaceNumber.color)
                }

                Section(String(localized: "Cuts.Project.CanvasSize")) {
                    PixelFieldRow(title: "Cuts.Common.Width", value: $editor.document.template.canvasSize.width)
                    PixelFieldRow(title: "Cuts.Common.Height", value: $editor.document.template.canvasSize.height)
                }

                Section(String(localized: "Cuts.Layers.OuterOutline")) {
                    PixelFieldRow(title: "Cuts.Layers.Thickness", value: $editor.document.template.outerBorderThickness)
                    ColorPickerRow(
                        title: String(localized: "Cuts.Common.Color"),
                        color: $editor.document.template.outerBorderColor
                    )
                }

                Section(String(localized: "Cuts.Layers.InnerOutline")) {
                    PixelFieldRow(title: "Cuts.Layers.Thickness", value: $editor.document.template.innerBorderThickness)
                    ColorPickerRow(
                        title: String(localized: "Cuts.Common.Color"),
                        color: $editor.document.template.innerBorderColor
                    )
                }

                Section(String(localized: "Cuts.Layers.CheckboxArea")) {
                    Toggle(
                        String(localized: "Cuts.Layers.CheckboxArea.Enabled"),
                        isOn: $editor.document.template.checkboxAreaEnabled
                    )
                    if editor.document.template.checkboxAreaEnabled {
                        PixelFieldRow(
                            title: "Cuts.Common.Width",
                            value: $editor.document.template.checkboxAreaSize.width
                        )
                        PixelFieldRow(
                            title: "Cuts.Common.Height",
                            value: $editor.document.template.checkboxAreaSize.height
                        )
                    }
                }

                Section(String(localized: "Cuts.Layers.TextArea")) {
                    Toggle(
                        String(localized: "Cuts.Layers.TextArea.Enabled"),
                        isOn: $editor.document.template.textAreaEnabled
                    )
                    if editor.document.template.textAreaEnabled {
                        Picker(
                        String(localized: "Cuts.Common.Position"),
                        selection: $editor.document.template.textAreaPosition
                    ) {
                            ForEach(TextAreaPosition.allCases, id: \.self) { pos in
                                Text(pos.localizedName).tag(pos)
                            }
                        }
                        PixelFieldRow(title: "Cuts.Common.Height", value: $editor.document.template.textAreaHeight)
                        Toggle(
                            String(localized: "Cuts.Layers.TextArea.Transparent"),
                            isOn: $editor.document.template.textAreaTransparent
                        )
                    }
                }
            }
        .listSectionSpacing(.compact)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(String(localized: "Cuts.Document.Title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .confirm) { dismiss() }
            }
        }
    }
}
