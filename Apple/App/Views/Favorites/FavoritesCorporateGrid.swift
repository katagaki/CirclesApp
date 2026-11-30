import SwiftData
import SwiftUI
import AXiS
import RADiUS

struct FavoritesCorporateGrid: View {

    @Environment(Events.self) var planner
    @Environment(Favorites.self) var favorites

    @Query var visits: [CorporateVisitEntry]

    let gridSpacing: CGFloat = 1.0

    let booths: [CorporateBooth]
    let columns: Int
    let onSelect: (CorporateBooth) -> Void
    let onDoubleTap: ((CorporateBooth) -> Void)?

    var gridItems: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: max(1, columns - 1))
    }

    var visitedBoothIDs: Set<Int> {
        let currentEvent = planner.activeEventNumber
        return Set(visits.filter { $0.eventNumber == currentEvent }.map(\.boothID))
    }

    var groupedBooths: [(WebCatalogColor, [CorporateBooth])] {
        var byColor: [WebCatalogColor: [CorporateBooth]] = [:]
        for booth in booths {
            let color = favorites.corporateItems[booth.id]?.color ?? .uncolored
            byColor[color, default: []].append(booth)
        }
        return WebCatalogColor.allCases.compactMap { color in
            guard let list = byColor[color], !list.isEmpty else { return nil }
            return (color, list.sorted { $0.boothNumber < $1.boothNumber })
        }
    }

    var body: some View {
        let visited = visitedBoothIDs
        VStack(alignment: .leading, spacing: 0.0) {
            if favorites.isGroupedByColor {
                ForEach(groupedBooths, id: \.0) { color, colorBooths in
                    LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                        ForEach(colorBooths) { booth in
                            boothCell(booth, isVisited: visited.contains(booth.id))
                        }
                    }
                    .background(color.backgroundColor().tertiary)
                }
            } else {
                LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                    ForEach(booths.sorted { $0.boothNumber < $1.boothNumber }) { booth in
                        boothCell(booth, isVisited: visited.contains(booth.id))
                    }
                }
            }
        }
    }

    @ViewBuilder
    func boothCell(_ booth: CorporateBooth, isVisited: Bool) -> some View {
        let tile = CorporateCutImage(boothID: booth.id)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .overlay(alignment: .topLeading) {
                if isVisited {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.callout)
                        .foregroundStyle(.white, Color.accentColor)
                        .padding(4.0)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                CircleBlockPill(LocalizedStringKey(String(booth.boothNumber)), size: .small)
                    .padding(2.0)
            }
            .accessibilityLabel(booth.name)

        if let onDoubleTap {
            tile.onFastDoubleTap(doubleTap: {
                onDoubleTap(booth)
            }, singleTap: {
                onSelect(booth)
            })
        } else {
            Button {
                onSelect(booth)
            } label: {
                tile
            }
            .buttonStyle(.plain)
        }
    }
}
