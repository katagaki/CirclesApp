import SwiftUI

struct LoginSheetModifier: ViewModifier {

    @Environment(Authenticator.self) var authenticator
    @Environment(Unifier.self) var unifier

    @State var isPresentingLogin: Bool = false

    func body(content: Content) -> some View {
        content
            .onChange(of: authenticator.isAuthenticating, initial: true) { _, isAuthenticating in
                if isAuthenticating {
                    if unifier.isPresenting {
                        unifier.isMyComiketPresenting = false
                        unifier.close()
                        Task {
                            try? await Task.sleep(for: .seconds(0.4))
                            if authenticator.isAuthenticating {
                                isPresentingLogin = true
                            }
                        }
                    } else {
                        isPresentingLogin = true
                    }
                } else {
                    isPresentingLogin = false
                }
            }
            .sheet(isPresented: $isPresentingLogin) {
                authenticator.didFinishAuthenticating = true
            } content: {
                LoginView()
                    .environment(authenticator)
                    .interactiveDismissDisabled()
                    .sharedMapSheets(host: .login)
            }
    }
}

extension View {
    func loginSheet() -> some View {
        self.modifier(LoginSheetModifier())
    }
}
