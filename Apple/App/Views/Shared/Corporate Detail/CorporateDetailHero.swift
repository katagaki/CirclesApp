import SwiftUI
import AXiS

struct CorporateDetailHero: View {

    @Environment(Favorites.self) var favorites

    let booth: CorporateBooth

    var favorite: CorporateFavoriteItem? {
        favorites.corporateItems[booth.id]
    }

    var favoriteMemo: String {
        favorite?.memo.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8.0) {
            CorporateCutImage(boothID: booth.id)
                .frame(maxWidth: .infinity)
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .overlay(alignment: .topLeading) {
                    CorporateDetailVisitToggle(booth: booth)
                }
                .overlay(alignment: .topTrailing) {
                    if let favorite {
                        Circle()
                            .fill(favorite.color.backgroundColor())
                            .frame(width: 16.0, height: 16.0)
                            .overlay {
                                Circle()
                                    .stroke(.white, lineWidth: 2.0)
                            }
                            .shadow(color: .black.opacity(0.25), radius: 2.0)
                            .padding(8.0)
                    }
                }
            HStack(spacing: 5.0) {
                CircleBlockPill("Shared.Building.Corporate", size: .large)
                CircleBlockPill(LocalizedStringKey(String(booth.boothNumber)), size: .large)
            }
            if !favoriteMemo.isEmpty {
                InfoStackSection(
                    title: "Shared.Memo.Favorites",
                    contents: favoriteMemo,
                    canTranslate: false,
                    showContextMenu: false
                )
            }
        }
        .padding(.vertical, 8.0)
    }
}
