import SwiftUI

struct SharedMapDestinationSection: View {

    let package: SharedMapPackage
    let existingEvent: CustomEvent
    @Binding var replacedEventID: UUID?

    var body: some View {
        Section {
            Picker("CustomEvents.Import.Event", selection: $replacedEventID) {
                Text(existingEvent.name).tag(UUID?.some(existingEvent.id))
                Text("CustomEvents.Import.NewEvent").tag(UUID?.none)
            }
        } footer: {
            if replacedEventID != nil {
                switch SharedMapStatus(package: package, existing: existingEvent) {
                case .new: EmptyView()
                case .update: Text("CustomEvents.Shared.Update")
                case .upToDate: Text("CustomEvents.Shared.UpToDate")
                case .replacesEdits: Text("CustomEvents.Shared.ReplacesEdits")
                case .older: Text("CustomEvents.Shared.Older")
                }
            }
        }
    }
}
