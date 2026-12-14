import SwiftUI

struct MyAccountlessSection: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(Unifier.self) var unifier

    var body: some View {
        Section {
            HStack(spacing: 14.0) {
                MyProfilePhoto()
                    .frame(width: 60.0, height: 60.0)
                Text("My.Accountless.Title")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .lineLimit(1)
            }
            .padding(.vertical, 2.0)
            Button("Shared.Login") {
                unifier.isMyComiketPresenting = false
                unifier.close()
                Task {
                    try? await Task.sleep(for: .seconds(0.4))
                    authenticator.exitWithoutAccount()
                }
            }
        }
    }
}
