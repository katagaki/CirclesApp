import SwiftUI

struct CircleLocationMaker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Authenticator.self) private var authenticator
    @Environment(CustomEventStore.self) private var customEvents
    @Environment(Events.self) private var planner
    @Environment(Unifier.self) private var unifier

    @State private var useAccount = false

    var body: some View {
        let source = CircleLocationSource.current(
            authenticator: authenticator, customEvents: customEvents, eventNumber: planner.activeEventNumber,
            isDataReady: unifier.isDataReady
        )
        Group {
            if case .event(let number, let revision) = source {
                CircleLocationPicker(eventNumber: number, customEvent: revision == nil ? nil : customEvents.activeEvent)
            } else {
                NavigationStack {
                    Group {
                        if source == .loading {
                            ProgressView()
                        } else if source == .needsAccount {
                            accountPrompt
                        } else {
                            ContentUnavailableView("Location.NoMap", systemImage: "map")
                        }
                    }
                    .navigationTitle("CircleTools.Location")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(role: .close) { dismiss() }
                        }
                    }
                }
            }
        }
        .id(source)
        .onDisappear {
            guard useAccount, authenticator.isUsingWithoutAccount else { return }
            unifier.sheetPath = []
            authenticator.exitWithoutAccount()
        }
    }

    private var accountPrompt: some View {
        ContentUnavailableView {
            Label {
                Text("Location.Account.Title")
            } icon: {
                Image(systemName: "mappin.and.ellipse").accessibilityHidden(true)
            }
        } description: {
            Text("Location.Account")
        } actions: {
            if authenticator.isUsingWithoutAccount {
                Button("My.Accountless.Login") {
                    useAccount = true
                    dismiss()
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
            }
        }
    }
}
