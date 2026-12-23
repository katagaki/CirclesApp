import SwiftUI

struct SpacePickerView: View {

    @Environment(\.dismiss) var dismiss

    let event: CustomEvent
    @Binding var selectedMapID: Int?
    @Binding var selectedSpace: CustomMapSpace?

    @State private var searchText: String = ""

    var selectedMap: CustomMap? {
        if let selectedMapID, let match = event.maps.first(where: { $0.id == selectedMapID }) {
            return match
        }
        return event.maps.first
    }

    var groupedSpaces: [(blockName: String, spaces: [CustomMapSpace])] {
        guard let map = selectedMap else { return [] }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered: [CustomMapSpace]
        if query.isEmpty {
            filtered = map.spaces
        } else {
            let normalizedQuery = Self.normalizeSearchText(query)
            filtered = map.spaces.filter { space in
                let display = Self.normalizeSearchText(space.displayName)
                let plain = Self.normalizeSearchText("\(space.blockName)\(space.spaceNumber)")
                let block = Self.normalizeSearchText(space.blockName)
                return display.contains(normalizedQuery)
                    || plain.contains(normalizedQuery)
                    || block.contains(normalizedQuery)
                    || Self.normalizeSearchText(space.name ?? "").contains(normalizedQuery)
                    || String(space.spaceNumber).contains(normalizedQuery)
            }
        }

        let named = filtered.filter { $0.spaceNumber == 0 }
            .sorted { $0.blockName.localizedStandardCompare($1.blockName) == .orderedAscending }
        let grouped = Dictionary(grouping: filtered.filter { $0.spaceNumber != 0 }, by: \.blockName)
        let blocks = grouped
            .map { (blockName: $0.key, spaces: $0.value.sorted { $0.spaceNumber < $1.spaceNumber }) }
            .sorted { lhs, rhs in
                if lhs.blockName == "?" { return false }
                if rhs.blockName == "?" { return true }
                return lhs.blockName.localizedStandardCompare(rhs.blockName) == .orderedAscending
            }
        let namedTitle = String(localized: "CustomEvents.SpacePicker.Named")
        return (named.isEmpty ? [] : [(blockName: namedTitle, spaces: named)]) + blocks
    }

    var body: some View {
        List {
            if event.maps.count > 1 {
                Section {
                    Picker("CustomEvents.Import.Hall", selection: Binding(
                        get: { selectedMap?.id ?? 0 },
                        set: { newID in
                            selectedMapID = newID
                            if selectedSpace != nil,
                               let map = event.maps.first(where: { $0.id == newID }),
                               !map.spaces.contains(where: { $0.id == selectedSpace?.id }) {
                                selectedSpace = nil
                            }
                        }
                    )) {
                        ForEach(event.maps) { map in
                            Text("\(map.hallName) (\(String(localized: "Shared.\(map.dayID)th.Day")))")
                                .tag(map.id)
                        }
                    }
                }
            }

            if groupedSpaces.isEmpty {
                ContentUnavailableView(
                    "CustomEvents.SpacePicker.Empty",
                    systemImage: "square.grid.2x2",
                    description: Text("CustomEvents.SpacePicker.Empty.Description")
                )
            } else {
                ForEach(groupedSpaces, id: \.blockName) { group in
                    Section(group.blockName) {
                        ForEach(group.spaces) { space in
                            Button {
                                selectedMapID = selectedMap?.id
                                selectedSpace = space
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2.0) {
                                        Text(space.displayName)
                                            .foregroundStyle(.primary)
                                        if let subtitle = space.subtitle {
                                            Text(subtitle)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if selectedSpace?.id == space.id {
                                        Image(systemName: "checkmark")
                                            .fontWeight(.semibold)
                                            .foregroundStyle(.accent)
                                    }
                                }
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: Text("CustomEvents.SpacePicker.SearchPrompt"))
        .navigationTitle("CustomEvents.SpacePicker.Title")
        .navigationBarTitleDisplayMode(.inline)
    }

    static func normalizeSearchText(_ text: String) -> String {
        (text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text).lowercased()
    }
}
