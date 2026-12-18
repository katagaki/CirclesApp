import SwiftUI

struct MyAccountSwitchButton: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(Unifier.self) var unifier

    var body: some View {
        Button {
            let wasAccountless = authenticator.isUsingWithoutAccount
            unifier.isMyComiketPresenting = false
            if wasAccountless && authenticator.resumableSession == nil {
                unifier.close()
            } else {
                unifier.sheetPath = []
            }
            Task {
                try? await Task.sleep(for: .seconds(0.4))
                if wasAccountless {
                    authenticator.exitWithoutAccount()
                } else {
                    authenticator.enterWithoutAccount()
                }
            }
        } label: {
            if !authenticator.isUsingWithoutAccount {
                Text("Login.UseWithoutAccount")
            } else if authenticator.resumableSession != nil {
                Text("My.Accountless.SwitchBack")
            } else {
                Text("My.Accountless.Login")
            }
        }
    }
}
