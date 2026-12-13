import SwiftData
import SwiftUI
import AXiS

struct FavoritesToolbar: ToolbarContent {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Favorites.self) var favorites
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    @Binding var displayMode: CircleDisplayMode
    @Binding var listDisplayMode: ListDisplayMode
    @Binding var gridColumns: Int

    var body: some ToolbarContent {

        ToolbarSpacer(.fixed, placement: .bottomBar)
        ToolbarItemGroup(placement: .bottomBar) {
            FavoritesColorFilterButton()
            if !selections.isCorporate {
                FavoritesHallFilterButton()
            }
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        if !selections.isCorporate {
            ToolbarItem(placement: .bottomBar) {
                if authenticator.isUsingWithoutAccount {
                    Button {
                        unifier.addCircleRequest = AddCircleRequest()
                    } label: {
                        ToolbarButtonLabel("CustomEvents.AddCircle.Title", image: .system("plus"))
                    }
                    .labelStyle(.iconOnly)
                    .disabled(customEvents.activeEvent?.maps.isEmpty ?? true)
                } else {
                    refreshButton()
                }
            }
            ToolbarSpacer(.fixed, placement: .bottomBar)
        }
        ToolbarItem(placement: .bottomBar) {
            displaySettingsMenu()
        }
        SidebarPositionToolbarItem()
    }

    @ViewBuilder
    func refreshButton() -> some View {
        Button {
            Task { await favorites.refresh(authToken: authenticator.token) }
        } label: {
            if favorites.isRefreshing {
                ProgressView()
            } else {
                ToolbarButtonLabel("Shared.Refresh", image: .system("arrow.clockwise"))
            }
        }
        .labelStyle(.iconOnly)
        .disabled(authenticator.isOfflineModeActive || favorites.isRefreshing)
    }

    @ViewBuilder
    func displaySettingsMenu() -> some View {
        DisplaySettingsMenu(
            displayMode: $displayMode,
            listDisplayMode: $listDisplayMode,
            gridColumns: $gridColumns
        )
    }
}
