import SwiftUI

struct TextPropertiesSections: View {
    @Binding var element: TextElement

    var body: some View {
        Section("Cuts.TextEditor.Content") {
            TextField(String(localized: "Cuts.TextEditor.TextPlaceholder"), text: $element.content, axis: .vertical)
                .lineLimit(1...5)
        }

        Section("Cuts.TextEditor.Font") {
            FontPickerRow(selectedFontName: $element.fontName, label: String(localized: "Cuts.Common.Font"))
            HStack {
                Text("Cuts.Common.Size")
                Spacer()
                TextField("Cuts.Common.Size", value: $element.fontSize, format: FloatingPointFormatStyle<CGFloat>())
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Text("Cuts.Common.Px")
                    .foregroundStyle(.secondary)
                Stepper("", value: $element.fontSize, in: 1...999, step: 1)
                    .labelsHidden()
            }
        }

        Section("Cuts.Common.Color") {
            ColorPickerRow(title: String(localized: "Cuts.TextEditor.TextColor"), color: $element.color)
        }

        Section("Cuts.TextEditor.Outline") {
            Toggle("Cuts.TextEditor.Outline", isOn: $element.outline.enabled.animation(.smooth.speed(2.0)))
            if element.outline.enabled {
                ColorPickerRow(title: String(localized: "Cuts.TextEditor.OutlineColor"), color: $element.outline.color)
                HStack {
                    Text("Cuts.Common.Width")
                    Spacer()
                    Stepper("\(element.outline.width, specifier: "%.1f") pt",
                            value: $element.outline.width, in: 0.5...10, step: 0.5)
                }
            }
        }

        ElementShadowSection(shadow: $element.shadow)
        ElementRotationSection(rotation: $element.rotation)
    }
}

struct FontPickerRow: View {
    @Binding var selectedFontName: String
    let label: String

    @State private var showPicker = false
    @State private var fontPickerDetent: PresentationDetent = .large

    var body: some View {
        Button {
            showPicker = true
        } label: {
            HStack {
                Text(label)
                    .foregroundStyle(.primary)
                Spacer()
                Text(displayName(for: selectedFontName))
                    .font(.custom(selectedFontName, size: 15))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .tint(.primary)
        .sheet(isPresented: $showPicker) {
            FontPickerSheet(selectedFontName: $selectedFontName)
                .presentationDetents([.medium, .large], selection: $fontPickerDetent)
                .presentationBackgroundInteraction(.enabled)
                .presentationContentInteraction(.scrolls)
        }
    }

    private func displayName(for fontName: String) -> String {
        if let font = UIFont(name: fontName, size: 12) {
            return font.familyName + " " + Self.styleName(from: fontName, family: font.familyName)
        }
        return fontName
    }

    fileprivate static func styleName(from fontName: String, family: String) -> String {
        let stripped = fontName
            .replacingOccurrences(of: family.replacingOccurrences(of: " ", with: ""), with: "")
            .replacingOccurrences(of: "-", with: "")
        return stripped.isEmpty ? String(localized: "Cuts.Fonts.Regular") : stripped
    }
}

struct FontPickerSheet: View {
    @Binding var selectedFontName: String
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var fontFamilies: [(family: String, fonts: [String])] {
        UIFont.familyNames.sorted().compactMap { family in
            let fonts = UIFont.fontNames(forFamilyName: family).sorted()
            guard !fonts.isEmpty else { return nil }
            return (family: family, fonts: fonts)
        }
    }

    private var filteredFamilies: [(family: String, fonts: [String])] {
        if searchText.isEmpty { return fontFamilies }
        return fontFamilies.filter { $0.family.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filteredFamilies, id: \.family) { family in
                    Section(family.family) {
                        ForEach(family.fonts, id: \.self) { fontName in
                            Button {
                                selectedFontName = fontName
                                dismiss()
                            } label: {
                                HStack {
                                    Text(FontPickerRow.styleName(from: fontName, family: family.family))
                                        .font(.custom(fontName, size: 17))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    if selectedFontName == fontName {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                            .tint(.primary)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: Text("Cuts.Fonts.Search"))
            .navigationTitle(String(localized: "Cuts.Fonts.Title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarRole(.navigationStack)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}

struct ColorPickerRow: View {
    let title: String
    @Binding var color: CodableColor

    var body: some View {
        ColorPicker(title, selection: Binding(
            get: { color.color },
            set: { color = CodableColor(color: $0) }
        ))
    }
}
