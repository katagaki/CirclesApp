import SwiftUI

struct OnHandRootView: View {

    @Environment(OnHandStore.self) var store

    var body: some View {
        NavigationStack {
            if store.payload.guide != nil && !store.isShowingFavoritesDuringGuide {
                GuideView()
            } else if store.payload.favorites.isEmpty {
                WaitingForPhoneView()
            } else {
                RouteView()
            }
        }
    }
}

struct WaitingForPhoneView: View {

    @Environment(OnHandStore.self) var store

    var body: some View {
        ContentUnavailableView {
            Label("OnHand.NoFavorites", systemImage: "iphone.gen3.radiowaves.left.and.right")
        } description: {
            Text("OnHand.NoFavorites.Description")
        }
    }
}
