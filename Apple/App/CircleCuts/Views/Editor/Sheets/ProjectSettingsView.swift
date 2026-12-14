import SwiftUI

// MARK: - Project Settings View

/// Shows document-level settings: circle info, space number, canvas size, and layout.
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
                // Circle Info
                Section(String(localized: "Cuts.Document.CircleInfo")) {
                    TextField(String(localized: "Cuts.Document.CircleName"), text: $editor.document.circleName)
                        .autocorrectionDisabled()
                    TextField(String(localized: "Cuts.SpaceNumber.Placeholder"), text: $editor.document.spaceNumber.text)
                        .autocorrectionDisabled()
                }

                // Space Number Style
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

                // Canvas Size
                Section(String(localized: "Cuts.Project.CanvasSize")) {
                    HStack {
                        Text("Cuts.Common.Width")
                        Spacer()
                        TextField(
                            "Cuts.Common.Width",
                            value: $editor.document.template.canvasSize.width,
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
                            value: $editor.document.template.canvasSize.height,
                            format: FloatingPointFormatStyle<CGFloat>()
                        )
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("Cuts.Common.Px")
                    }
                }

                // Outer Outline
                Section(String(localized: "Cuts.Layers.OuterOutline")) {
                    HStack {
                        Text(String(localized: "Cuts.Layers.Thickness"))
                        Spacer()
                        TextField(
                            String(localized: "Cuts.Layers.Thickness"),
                            value: $editor.document.template.outerBorderThickness,
                            format: FloatingPointFormatStyle<CGFloat>()
                        )
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                        Text("Cuts.Common.Px")
                    }
                    ColorPickerRow(
                        title: String(localized: "Cuts.Common.Color"),
                        color: $editor.document.template.outerBorderColor
                    )
                }

                // Inner Outline
                Section(String(localized: "Cuts.Layers.InnerOutline")) {
                    HStack {
                        Text(String(localized: "Cuts.Layers.Thickness"))
                        Spacer()
                        TextField(
                            String(localized: "Cuts.Layers.Thickness"),
                            value: $editor.document.template.innerBorderThickness,
                            format: FloatingPointFormatStyle<CGFloat>()
                        )
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                        Text("Cuts.Common.Px")
                    }
                    ColorPickerRow(
                        title: String(localized: "Cuts.Common.Color"),
                        color: $editor.document.template.innerBorderColor
                    )
                }

                // Checkbox Area
                Section(String(localized: "Cuts.Layers.CheckboxArea")) {
                    Toggle(
                        String(localized: "Cuts.Layers.CheckboxArea.Enabled"),
                        isOn: $editor.document.template.checkboxAreaEnabled
                    )
                    if editor.document.template.checkboxAreaEnabled {
                        HStack {
                            Text("Cuts.Common.Width")
                            Spacer()
                            TextField(
                                "Cuts.Common.Width",
                                value: $editor.document.template.checkboxAreaSize.width,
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
                                value: $editor.document.template.checkboxAreaSize.height,
                                format: FloatingPointFormatStyle<CGFloat>()
                            )
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                            Text("Cuts.Common.Px")
                        }
                    }
                }

                // Text Area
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
                        HStack {
                            Text("Cuts.Common.Height")
                            Spacer()
                            TextField(
                                "Cuts.Common.Height",
                                value: $editor.document.template.textAreaHeight,
                                format: FloatingPointFormatStyle<CGFloat>()
                            )
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                            Text("Cuts.Common.Px")
                        }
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
