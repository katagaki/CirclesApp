import SwiftUI
import SwiftData
import UIKit

struct BoothRegisterView: View {
    @Environment(\.horizontalSizeClass) private var hSize
    @AppStorage("BoothRegister.KeepScreenOn") private var keepScreenOn = false
    @AppStorage(wrappedValue: false, "BoothRegister.HasSeenOnboarding") private var hasSeenOnboarding: Bool
    @State private var isOnboardingPresented = false

    var body: some View {
        Group {
            if hSize == .regular {
                IPadRootView()
            } else {
                EventsListView()
            }
        }
        .modelContainer(boothRegisterModelContainer)
        .sheet(isPresented: $isOnboardingPresented) {
            BoothRegisterOnboardingView()
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = keepScreenOn
            if !hasSeenOnboarding {
                isOnboardingPresented = true
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: keepScreenOn) { _, newValue in
            UIApplication.shared.isIdleTimerDisabled = newValue
        }
    }
}
