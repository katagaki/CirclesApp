import SwiftUI
import AXiS
import RADiUS

struct FavoritesCorporateGrid: View {

    @Environment(Favorites.self) var favorites

    let gridSpacing: CGFloat = 1.0

    let booths: [CorporateBooth]
    let columns: Int
    let onSelect: (CorporateBooth) -> Void
    let onDoubleTap: ((CorporateBooth) -> Void)?

    @State var width: CGFloat = 0.0

    var gridItems: [GridItem] {
        let count = GridDisplayMode.displayedColumns(max(1, columns - 1), width: width)
        return Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: count)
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
        VStack(alignment: .leading, spacing: 0.0) {
            if favorites.isGroupedByColor {
                ForEach(groupedBooths, id: \.0) { color, colorBooths in
                    LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                        ForEach(colorBooths) { booth in
                            boothCell(booth)
                        }
                    }
                    .background(color.backgroundColor().tertiary)
                }
            } else {
                LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                    ForEach(booths.sorted { $0.boothNumber < $1.boothNumber }) { booth in
                        boothCell(booth)
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    @ViewBuilder
    func boothCell(_ booth: CorporateBooth) -> some View {
        let tile = CorporateCutImage(boothID: booth.id, showStatus: true)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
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
