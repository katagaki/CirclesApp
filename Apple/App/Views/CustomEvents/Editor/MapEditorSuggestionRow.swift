import SwiftUI

struct MapEditorSuggestionRow: View {

    let suggestions: [String]
    let onPick: (String) -> Void

    var body: some View {
        if !suggestions.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 8.0) {
                    ForEach(suggestions, id: \.self) { suggestion in
                        Button { onPick(suggestion) } label: {
                            Text(suggestion).lineLimit(1).frame(maxWidth: 220.0)
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }
}
