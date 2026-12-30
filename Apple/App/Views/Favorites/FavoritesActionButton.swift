import SwiftUI

struct FavoritesActionButton: View {
    @Environment(Authenticator.self) private var authenticator
    @Environment(CustomEventStore.self) private var customEvents
    @Environment(Favorites.self) private var favorites
    @Environment(Unifier.self) private var unifier

    var body: some View {
        Button {
            if authenticator.isUsingWithoutAccount {
                unifier.addCircleRequest = AddCircleRequest()
            } else {
                Task { await favorites.refresh(authToken: authenticator.token) }
            }
        } label: {
            if unifier.displayMode == .panel {
                label.panelIcon()
            } else {
                label.labelStyle(.iconOnly)
            }
        }
        .disabled(isDisabled)
    }

    @ViewBuilder
    private var label: some View {
        if authenticator.isUsingWithoutAccount {
            Label("CustomEvents.AddCircle.Title", systemImage: "plus")
        } else if favorites.isRefreshing {
            ProgressView()
        } else {
            Label("Shared.Refresh", systemImage: "arrow.clockwise")
        }
    }

    private var isDisabled: Bool {
        if authenticator.isUsingWithoutAccount {
            return customEvents.activeEvent?.maps.isEmpty ?? true
        }
        return authenticator.isOfflineModeActive || favorites.isRefreshing
    }
}
