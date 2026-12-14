import SwiftUI

struct GuideMenuView: View {

    @Environment(OnHandStore.self) var store
    @Environment(\.dismiss) var dismiss

    var guide: OnHandGuide? {
        store.payload.guide
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6.0) {
                if let guide, !guide.items.isEmpty {
                    NavigationLink {
                        GuideBuysView()
                    } label: {
                        Label("OnHand.Buys", systemImage: "cart.fill")
                    }
                }

                if let guide, guide.canReportBlocked, !guide.isFinished, !guide.isTrapped {
                    Button {
                        store.guideReportBlocked()
                        dismiss()
                    } label: {
                        Label("OnHand.Guide.Detour", systemImage: "arrow.triangle.branch")
                    }
                }

                if !store.payload.favorites.isEmpty {
                    Button {
                        store.isShowingFavoritesDuringGuide = true
                        dismiss()
                    } label: {
                        Label("OnHand.Guide.Favorites", systemImage: "star.fill")
                    }
                }

                Button(role: .destructive) {
                    store.guideEnd()
                    dismiss()
                } label: {
                    Label("OnHand.Guide.End", systemImage: "xmark")
                }

                if !store.payload.eventName.isEmpty {
                    Text(store.payload.eventName)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 4.0)
                }
            }
            .padding(.horizontal, 4.0)
        }
        .navigationTitle("OnHand.Guide")
    }
}
