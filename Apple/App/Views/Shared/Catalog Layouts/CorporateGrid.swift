import SwiftData
import SwiftUI
import AXiS

struct CorporateGrid: View {

    @Environment(Events.self) var planner
    @Environment(Favorites.self) var favorites

    @Query var visits: [CorporateVisitEntry]

    let gridSpacing: CGFloat = 1.0

    var booths: [CorporateBooth]
    var columns: Int
    var showsOverlayWhenEmpty: Bool = true
    var onSelect: (CorporateBooth) -> Void
    var onDoubleTap: ((CorporateBooth) -> Void)?

    var gridItems: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: max(1, columns - 1))
    }

    var visitedBoothIDs: Set<Int> {
        let currentEvent = planner.activeEventNumber
        return Set(visits.filter { $0.eventNumber == currentEvent }.map(\.boothID))
    }

    var body: some View {
        let visited = visitedBoothIDs
        ScrollView {
            LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                ForEach(booths) { booth in
                    if let onDoubleTap {
                        boothTile(booth, isVisited: visited.contains(booth.id))
                            .onFastDoubleTap(doubleTap: {
                                onDoubleTap(booth)
                            }, singleTap: {
                                onSelect(booth)
                            })
                    } else {
                        Button {
                            onSelect(booth)
                        } label: {
                            boothTile(booth, isVisited: visited.contains(booth.id))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .overlay {
            if booths.isEmpty && showsOverlayWhenEmpty {
                ContentUnavailableView.search
            }
        }
    }

    @ViewBuilder
    func boothTile(_ booth: CorporateBooth, isVisited: Bool) -> some View {
        let favorite = favorites.corporateItems[booth.id]
        CorporateCutImage(boothID: booth.id)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .overlay {
                if let favorite {
                    favorite.color.backgroundColor().opacity(0.18)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topLeading) {
                if isVisited {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.callout)
                        .foregroundStyle(.white, Color.accentColor)
                        .padding(4.0)
                }
            }
            .overlay(alignment: .topTrailing) {
                if let favorite {
                    Circle()
                        .fill(favorite.color.backgroundColor())
                        .frame(width: 10.0, height: 10.0)
                        .overlay {
                            Circle()
                                .stroke(.white, lineWidth: 1.5)
                        }
                        .padding(4.0)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                CircleBlockPill(LocalizedStringKey(String(booth.boothNumber)), size: .small)
                    .padding(2.0)
            }
            .accessibilityLabel(booth.name)
    }
}
