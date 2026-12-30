import SwiftUI

struct PanelSearch: View {
    @Environment(UserSelections.self) private var selections
    @Environment(Unifier.self) private var unifier

    @Binding var text: String
    @Binding var isPresented: Bool
    @FocusState private var focused: Bool

    private var prompt: LocalizedStringKey {
        if !unifier.showsPanelFilterTitles { return "MapPanel.Search" }
        return selections.isCorporate ? "MapPanel.SearchBooth" : "MapPanel.SearchCircle"
    }

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .accessibilityHidden(true)
            TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Color.primary.opacity(0.58)))
                .textFieldStyle(.plain)
                .focused($focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("MapPanel.ClearSearch")
            }
        }
        .font(.body.weight(.medium))
        .padding(.leading, 14)
        .padding(.trailing, text.isEmpty ? 14 : 0)
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(.capsule)
        .onTapGesture { focused = true }
        .glassEffect(.regular.interactive(), in: .capsule)
        .onChange(of: isPresented, initial: true) { focused = isPresented }
        .onChange(of: focused) { isPresented = focused }
    }
}
