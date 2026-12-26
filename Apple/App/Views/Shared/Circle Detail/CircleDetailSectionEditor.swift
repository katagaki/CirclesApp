import SwiftUI

struct CircleDetailSectionEditor: View {

    @Environment(\.dismiss) var dismiss

    @AppStorage(wrappedValue: "", "Circles.Detail.SectionOrder") var sectionOrderStorage: String
    @AppStorage(wrappedValue: "", "Circles.Detail.HiddenSections") var hiddenSectionsStorage: String

    @State var orderedSections: [CircleDetailSection] = CircleDetailSection.defaultOrder
    @State var hiddenSections: Set<CircleDetailSection> = []

    var body: some View {
        List {
            ForEach(orderedSections) { section in
                Toggle(isOn: Binding(
                    get: { !hiddenSections.contains(section) },
                    set: { isVisible in
                        if isVisible {
                            hiddenSections.remove(section)
                        } else {
                            hiddenSections.insert(section)
                        }
                    }
                )) {
                    Text(section.localizedName)
                }
            }
            .onMove { from, destination in
                orderedSections.move(fromOffsets: from, toOffset: destination)
            }
        }
        .listStyle(.plain)
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Circles.Detail.SectionEditor.Title")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .confirm) {
                    save()
                }
            }
        }
        .onAppear {
            orderedSections = CircleDetailSection.decodeOrder(sectionOrderStorage)
            hiddenSections = Set(CircleDetailSection.decodeHidden(hiddenSectionsStorage))
        }
    }

    func save() {
        sectionOrderStorage = encodeSections(orderedSections)
        hiddenSectionsStorage = encodeSections(Array(hiddenSections))
        dismiss()
    }

    func encodeSections(_ sections: [CircleDetailSection]) -> String {
        let rawValues = sections.map(\.rawValue)
        if let data = try? JSONEncoder().encode(rawValues) {
            return String(data: data, encoding: .utf8) ?? ""
        }
        return ""
    }
}
