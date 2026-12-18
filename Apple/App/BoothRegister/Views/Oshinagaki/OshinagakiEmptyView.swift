import SwiftUI

struct OshinagakiEmptyView: View {
    @Binding var showEdit: Bool

    var body: some View {
        ContentUnavailableView {
            Label("Register.Oshinagaki.Empty.Title", systemImage: "photo.on.rectangle.angled")
        } description: {
            Text("Register.Oshinagaki.Empty.Description")
        } actions: {
            Button { showEdit = true } label: {
                Label("Register.Oshinagaki.Empty.Action", systemImage: "pencil")
            }
            .buttonStyle(.borderedProminent)
        }
    }
}
