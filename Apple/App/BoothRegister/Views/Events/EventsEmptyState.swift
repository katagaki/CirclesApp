import SwiftUI

struct EventsEmptyState: View {
    var onAdd: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Register.Events.Empty.Title", systemImage: "calendar")
        } description: {
            Text("Register.Events.Empty.Description")
        } actions: {
            Button {
                onAdd()
            } label: {
                Label("Register.Events.Empty.Action", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
    }
}
