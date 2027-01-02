import SwiftUI
import AXiS
import RADiUS

struct CorporateDetailToolbar: ToolbarContent {

    @Environment(\.openURL) var openURL
    @Environment(Events.self) var planner
    @Environment(Unifier.self) var unifier
    @Environment(Favorites.self) var favorites

    let booth: CorporateBooth
    let links: [CorporateLink]
    @Binding var isFavoriteSyncAlertPresented: Bool

    @State var isFavoritesPopoverPresented: Bool = false
    @AppStorage(wrappedValue: false, "Corporate.HasSeenFavoritesSyncNotice") var hasSeenFavoritesSyncNotice: Bool

    var favorite: CorporateFavoriteItem? {
        favorites.corporateItems[booth.id]
    }

    var urls: [URL] {
        links.compactMap(\.linkURL)
    }

    var body: some ToolbarContent {
        ToolbarItem(placement: unifier.isLandscapeSheet ? .topBarLeading : .bottomBar) {
            Button {
                isFavoritesPopoverPresented = true
            } label: {
                ToolbarButtonLabel(
                    "Shared.Favorite",
                    image: .system(favorite != nil ? "star.fill" : "star")
                )
            }
            .tint(favorite?.color.backgroundColor())
            #if targetEnvironment(macCatalyst)
            .sheet(isPresented: $isFavoritesPopoverPresented) {
                favoritesPopover()
                    .presentationSizing(.fitted)
                    .interactiveDismissDisabled(false)
            }
            #else
            .popover(isPresented: $isFavoritesPopoverPresented, arrowEdge: unifier.isLandscapeSheet ? .top : .bottom) {
                favoritesPopover()
            }
            #endif
        }
        if !unifier.isLandscapeSheet {
            ToolbarSpacer(.flexible, placement: .bottomBar)
        }
        if urls.count == 1, let url = urls.first {
            ToolbarItem(placement: .bottomBar) {
                Button {
                    openURL(url)
                } label: {
                    ToolbarButtonLabel("Shared.Links", image: .system("link"))
                }
            }
        } else if urls.count > 1 {
            ToolbarItem(placement: .bottomBar) {
                Menu {
                    ForEach(urls, id: \.self) { url in
                        Button(url.absoluteString) {
                            openURL(url)
                        }
                    }
                } label: {
                    ToolbarButtonLabel("Shared.Links", image: .system("link"))
                }
            }
        }
    }

    @ViewBuilder
    func favoritesPopover() -> some View {
        FavoritePopover(
            initialColor: favorite?.color,
            initialMemo: favorite?.memo ?? "",
            isExistingFavorite: favorite != nil,
            onSave: { color, memo in
                let eventNumber = planner.activeEventNumber
                let boothID = booth.id
                let shouldShowSyncNotice = !hasSeenFavoritesSyncNotice
                if shouldShowSyncNotice {
                    hasSeenFavoritesSyncNotice = true
                }
                isFavoritesPopoverPresented = false
                Task {
                    await favorites.saveCorporateFavorite(
                        eventNumber: eventNumber,
                        boothID: boothID,
                        color: color,
                        memo: memo
                    )
                    if shouldShowSyncNotice {
                        try? await Task.sleep(for: .milliseconds(350))
                        isFavoriteSyncAlertPresented = true
                    }
                }
            },
            onDelete: {
                let eventNumber = planner.activeEventNumber
                let boothID = booth.id
                Task {
                    await favorites.deleteCorporateFavorite(
                        eventNumber: eventNumber,
                        boothID: boothID
                    )
                }
                isFavoritesPopoverPresented = false
            }
        )
    }
}
