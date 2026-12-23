import SwiftUI

struct MapEditorSpacePanel: View {

    let model: MapEditorModel
    let area: MapArea
    private let initialCode: String
    private let initialName: String
    @State private var code: String
    @State private var name: String
    @FocusState private var isNaming: Bool

    init(model: MapEditorModel, area: MapArea) {
        self.model = model
        self.area = area
        initialCode = area.code
        initialName = area.name
        _code = State(initialValue: area.code)
        _name = State(initialValue: area.name)
    }

    var body: some View {
        HStack(spacing: 8.0) {
            TextField("CustomEvents.Editor.Number", text: $code)
                .multilineTextAlignment(.center)
                .frame(width: 72.0)
                .onSubmit {
                    if name.isEmpty { name = model.name(forCode: code) }
                    commit()
                }
                .modifier(MapEditorFieldStyle())
            TextField("CustomEvents.Editor.Name", text: $name)
                .focused($isNaming)
                .submitLabel(.next)
                .onSubmit {
                    commit()
                    model.confirmAndContinue(typing: true)
                }
                .modifier(MapEditorFieldStyle())
            Button("CustomEvents.Editor.Close", systemImage: "xmark") {
                commit()
                model.selection = []
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .tint(.primary)
        }
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        if model.isDuplicate(code, of: area) {
            Label("CustomEvents.Editor.Duplicate", systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.orange)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        MapEditorSuggestionRow(suggestions: model.suggestions) { suggestion in
            name = suggestion
            commit()
        }
        HStack {
            Button("Shared.Delete", systemImage: "trash", role: .destructive) {
                model.deleteAndContinue()
            }
            .buttonStyle(.bordered)
            .tint(.red)
            Spacer()
            if model.checkCount > 0 {
                Text("CustomEvents.Editor.ToCheck.\(model.checkCount)")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Button(model.checkCount > 0 ? "CustomEvents.Editor.Next" : "CustomEvents.Editor.Done") {
                commit()
                model.confirmAndContinue()
            }
            .buttonStyle(.borderedProminent)
        }
        .buttonBorderShape(.capsule)
        .onDisappear { if code != initialCode || name != initialName { commit() } }
        .onAppear { isNaming = model.isTyping }
        .onChange(of: code) { model.setDraft(id: area.id, code: code, name: name) }
        .onChange(of: name) { model.setDraft(id: area.id, code: code, name: name) }
        .onChange(of: area) { _, new in
            code = new.code
            name = new.name
        }
    }

    private func commit() {
        model.setText(id: area.id, code: code, name: name)
    }
}
