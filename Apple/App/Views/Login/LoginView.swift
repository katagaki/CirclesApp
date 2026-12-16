import ORBiT
import SwiftUI

struct LoginView: View {

    @Environment(\.openURL) var openURL
    @Environment(Authenticator.self) var authenticator
    @Environment(SharedBuysSession.self) var sharedBuys

    @State var isOfflineModeConfirmationShowing: Bool = false

    let fadeHeight: CGFloat = 44.0

    var body: some View {
        @Bindable var authenticator = authenticator
        ScrollView {
            VStack(spacing: 20) {
                LoginHero()
                VStack(alignment: .leading, spacing: 18) {
                    Text("Login.Title")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    OnboardingRow(title: "Hero.Map.Title", message: "Hero.Map.Description") {
                        LoginHeroIcon(kind: .circles, size: 36)
                    }
                    OnboardingRow(title: "Hero.Favorites.Title", message: "Hero.Favorites.Description") {
                        LoginHeroIcon(kind: .favorites, size: 36)
                    }
                    OnboardingRow(title: "Route.Title", message: "Hero.Guide.Description") {
                        RouteOnboardingIcon(kind: .modes)
                    }
                    OnboardingRow(title: "Hero.Buys.Title", message: "Hero.Buys.Description") {
                        LoginHeroIcon(kind: .buys, size: 36)
                    }
                    OnboardingRow(title: "CircleTools.Title", message: "Hero.Tools.Description") {
                        BoothRegisterOnboardingIcon(kind: .calculation)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0.0) {
            VStack(spacing: 12.0) {
                Text("Login.Subtitle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let message = authenticator.authBroadcastMessage, !message.isEmpty {
                    Text(message)
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                Button {
                    if authenticator.canLogin {
                        #if !targetEnvironment(macCatalyst) && !os(visionOS)
                        authenticator.isWaitingForAuthenticationCode = true
                        #else
                        if let authURL = authenticator.authURL {
                            openURL(authURL)
                        }
                        #endif
                    } else {
                        Task {
                            await authenticator.refreshLoginInformation()
                        }
                    }
                } label: {
                    Group {
                        if authenticator.canLogin {
                            Text("Shared.Login")
                        } else if authenticator.isFetchingLoginInformation {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(.white)
                        } else {
                            Text("Shared.Retry")
                        }
                    }
                    .fontWeight(.bold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6.0)
                }
                .disabled(!authenticator.canLogin && authenticator.isFetchingLoginInformation)
                .clipShape(.capsule)
                .tint(.accent)
                .buttonStyle(.glassProminent)
                if authenticator.canUseOfflineMode {
                    Button {
                        isOfflineModeConfirmationShowing = true
                    } label: {
                        Text("Login.UseOffline")
                            .fontWeight(.bold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.0)
                    }
                    .clipShape(.capsule)
                    .tint(.accent)
                    .buttonStyle(.glass)
                }
                Button {
                    sharedBuys.isGuest = false
                    authenticator.enterWithoutAccount()
                } label: {
                    Text("Login.UseWithoutAccount")
                        .fontWeight(.bold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6.0)
                }
                .clipShape(.capsule)
                .tint(.accent)
                .buttonStyle(.glass)
            }
            .padding()
            .padding(.top, 2.0)
            // The scroll area deliberately bleeds under this stack, so scrim it with
            // the page's own ground. The fade is held in the overhang above the stack
            // so text dissolves before it reaches the buttons, and the hall is drawn
            // over the scrim rather than under it, so it survives.
            .background(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    Rectangle()
                        .fill(.background)
                        .mask {
                            VStack(spacing: 0.0) {
                                LinearGradient(
                                    colors: [.clear, .black],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(height: fadeHeight)
                                Rectangle()
                            }
                        }
                        .padding(.top, -fadeHeight)
                        .ignoresSafeArea(edges: .bottom)
                    Image("TokyoBigSight")
                        .resizable()
                        .scaledToFit()
                        .tint(.accent)
                        .opacity(0.07)
                        .ignoresSafeArea(edges: .bottom)
                        .offset(y: 50.0)
                }
                .allowsHitTesting(false)
            }
        }
        .alert("Alerts.OfflineMode.Enter.Title", isPresented: $isOfflineModeConfirmationShowing) {
            Button("Login.UseOffline") {
                authenticator.enterOfflineMode()
            }
            Button("Shared.Cancel", role: .cancel) {
            }
        } message: {
            Text("Alerts.OfflineMode.Enter.Message")
        }
        .task {
            await authenticator.refreshLoginInformation()
        }
        #if !os(visionOS)
        .sheet(isPresented: $authenticator.isWaitingForAuthenticationCode) {
            if let authURL = authenticator.authURL {
                SafariView(url: authURL)
                    .ignoresSafeArea()
            }
        }
        #endif
    }
}
