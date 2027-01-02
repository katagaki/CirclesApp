import Komponents
import SwiftUI
import RADiUS
import AXiS

struct CircleDetailToolbar: ToolbarContent {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Favorites.self) var favorites
    @Environment(Unifier.self) var unifier

    @Environment(\.openURL) var openURL

    let extendedInformation: ComiketCircleExtendedInformation
    let webCatalogInformation: WebCatalogCircle?
    @Binding var favoriteMemo: String

    @State var isFavoritesPopoverPresented: Bool = false
    @State var isCallingFavoritesAPI: Bool = false
    @State var selectedFavoriteColor: WebCatalogColor?

    @AppStorage(wrappedValue: true, "Events.Active.IsLatest") var isActiveEventLatest: Bool

    var body: some ToolbarContent {
        if authenticator.isUsingWithoutAccount ||
            (isActiveEventLatest && authenticator.effectiveOnlineState == .online) {
            ToolbarItem(placement: unifier.isLandscapeSheet ? .topBarLeading : .bottomBar) {
                if isCallingFavoritesAPI {
                    ProgressView()
                } else {
                    Button {
                        isFavoritesPopoverPresented = true
                    } label: {
                        ToolbarButtonLabel("Shared.Favorite", image: .system("star.fill"))
                    }
                    #if targetEnvironment(macCatalyst)
                    .sheet(isPresented: $isFavoritesPopoverPresented) {
                        favoritesPopover()
                            .presentationSizing(.fitted)
                            .interactiveDismissDisabled(false)
                    }
                    #else
                    .popover(
                        isPresented: $isFavoritesPopoverPresented,
                        arrowEdge: unifier.isLandscapeSheet ? .top : .bottom
                    ) {
                        favoritesPopover()
                    }
                    #endif
                    .onAppear {
                        reloadFavoriteColor()
                    }
                    .onChange(of: extendedInformation.webCatalogID) {
                        reloadFavoriteColor()
                    }
                }
            }
        }

        if !unifier.isLandscapeSheet {
            ToolbarSpacer(.flexible, placement: .bottomBar)
        }

        if authenticator.effectiveOnlineState == .online,
           let webCatalogInformation, !webCatalogInformation.onlineStores.isEmpty {
            ToolbarSpacer(.fixed, placement: .bottomBar)

            ToolbarItem(placement: .bottomBar) {
                Menu {
                    ForEach(webCatalogInformation.onlineStores, id: \.link) { onlineStore in
                        Button(onlineStore.name) {
                            if let url = URL(string: onlineStore.link) {
                                openURL(url)
                            }
                        }
                    }
                } label: {
                    ToolbarButtonLabel("Shared.Links", image: .system("link"))
                }
            }
        }

        if extendedInformation.twitterURL != nil ||
           extendedInformation.pixivURL != nil ||
           extendedInformation.circleMsPortalURL != nil {
            if let circleMsPortalURL = extendedInformation.circleMsPortalURL {
                ToolbarItem(placement: .bottomBar) {
                    SNSButton(circleMsPortalURL, showsLabel: false, type: .circleMs)
                }
            }

            if let pixivURL = extendedInformation.pixivURL {
                ToolbarItem(placement: .bottomBar) {
                    SNSButton(pixivURL, showsLabel: false, type: .pixiv)
                }
            }

            if let twitterURL = extendedInformation.twitterURL {
                ToolbarItem(placement: .bottomBar) {
                    SNSButton(twitterURL, showsLabel: false, type: .twitter)
                }
            }
        }

    }

    func reloadFavoriteColor() {
        selectedFavoriteColor = favorites.wcIDMappedItems?[extendedInformation.webCatalogID]?.favorite.color
        favoriteMemo = favorites.wcIDMappedItems?[extendedInformation.webCatalogID]?.favorite.memo ?? ""
    }

    func saveFavorite(color: WebCatalogColor, memo: String, isExisting: Bool) async {
        if authenticator.isUsingWithoutAccount {
            guard let eventID = customEvents.activeEvent?.id else { return }
            await customEvents.updateCircleFavorite(
                in: eventID,
                circleID: extendedInformation.id,
                color: color,
                memo: memo
            )
            selectedFavoriteColor = color
            favoriteMemo = memo
            return
        }
        if let token = authenticator.token {
            let actor = FavoritesActor(modelContainer: sharedModelContainer)
            let webCatalogID = extendedInformation.webCatalogID
            let favoritesSaveResult = isExisting ?
                await actor.update(webCatalogID, to: color, memo: memo, authToken: token) :
                await actor.add(webCatalogID, to: color, memo: memo, authToken: token)
            if favoritesSaveResult {
                let (items, wcIDMappedItems) = await actor.all(authToken: token)
                favorites.apply(items: items, wcIDMappedItems: wcIDMappedItems)
                selectedFavoriteColor = color
                favoriteMemo = memo
            }
        }
    }

    func deleteFavorite() async {
        if authenticator.isUsingWithoutAccount {
            guard let eventID = customEvents.activeEvent?.id else { return }
            await customEvents.deleteCircle(in: eventID, circleID: extendedInformation.id)
            selectedFavoriteColor = nil
            favoriteMemo = ""
            if !unifier.sheetPath.isEmpty {
                unifier.sheetPath.removeLast()
            }
            return
        }
        if let token = authenticator.token {
            let actor = FavoritesActor(modelContainer: sharedModelContainer)
            let favoritesDeleteResult = await actor.delete(
                extendedInformation.webCatalogID,
                authToken: token
            )
            if favoritesDeleteResult {
                let (items, wcIDMappedItems) = await actor.all(authToken: token)
                favorites.apply(items: items, wcIDMappedItems: wcIDMappedItems)
                selectedFavoriteColor = nil
                favoriteMemo = ""
            }
        }
    }

    @ViewBuilder
    func favoritesPopover() -> some View {
        FavoritePopover(
            initialColor: selectedFavoriteColor,
            initialMemo: favoriteMemo,
            isExistingFavorite: favorites.contains(webCatalogID: extendedInformation.webCatalogID),
            onSave: { color, memo in
                isCallingFavoritesAPI = true
                let isExisting = favorites.contains(webCatalogID: extendedInformation.webCatalogID)
                Task {
                    await saveFavorite(color: color, memo: memo, isExisting: isExisting)
                    isCallingFavoritesAPI = false
                }
                isFavoritesPopoverPresented = false
            },
            onDelete: {
                isCallingFavoritesAPI = true
                Task {
                    await deleteFavorite()
                    isCallingFavoritesAPI = false
                }
                isFavoritesPopoverPresented = false
            }
        )
    }
}
