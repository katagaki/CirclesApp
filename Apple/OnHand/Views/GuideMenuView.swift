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
                if let guide, !guide.stopSpace.isEmpty || !guide.stopName.isEmpty {
                    let color = OnHandColor(value: guide.colorValue)
                    let pendingItems = guide.items.filter { $0.statusValue == 0 }

                    HStack(alignment: .center, spacing: 8.0) {
                        CircleCutImage(circleID: guide.circleID, isCorporate: guide.isCorporate)
                            .frame(width: guide.isCorporate ? 48.0 : 38.0)

                        VStack(alignment: .leading, spacing: 2.0) {
                            SpaceLabel(label: guide.stopSpace, color: color, fontSize: 20.0)
                            if !guide.hallName.isEmpty {
                                Text(guide.hallName)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Text(guide.stopName)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            if !pendingItems.isEmpty {
                                Text("\(pendingItems.count) · ¥\(pendingItems.reduce(0) { $0 + $1.cost })")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 4.0)
                }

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
