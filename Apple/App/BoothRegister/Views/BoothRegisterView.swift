import SwiftUI
import SwiftData
import UIKit

struct BoothRegisterView: View {
    @Environment(\.horizontalSizeClass) private var hSize
    @AppStorage("BoothRegister.KeepScreenOn") private var keepScreenOn = false

    var body: some View {
        Group {
            if hSize == .regular {
                IPadRootView()
            } else {
                EventsListView()
            }
        }
        .modelContainer(boothRegisterModelContainer)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = keepScreenOn
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: keepScreenOn) { _, newValue in
            UIApplication.shared.isIdleTimerDisabled = newValue
        }
    }
}
